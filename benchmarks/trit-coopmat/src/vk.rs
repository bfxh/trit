//! Raw Vulkan setup: one instance, one physical device, one compute queue.
//!
//! Both entries under test run on this single device with this single queue, so
//! the adapter identity recorded in the JSONL applies to every sample.

use std::ffi::CStr;

use ash::vk;

pub struct Ctx {
    /// Kept alive deliberately: dropping the `Entry` unloads the Vulkan library
    /// and every function pointer the instance holds dangles with it.
    #[allow(dead_code)]
    pub entry: ash::Entry,
    pub instance: ash::Instance,
    pub device: ash::Device,
    pub queue: vk::Queue,
    pub qf: u32,
    pub pd: vk::PhysicalDevice,
    pub name: String,
    pub vendor: u32,
    pub device_id: u32,
    pub device_type: vk::PhysicalDeviceType,
    pub api_version: u32,
    pub driver_version: u32,
    pub pci_bus: String,
    pub subgroup_size: u32,
    pub max_shared: u32,
    pub max_invocations: u32,
    pub has_fault_ext: bool,
}

pub struct Buf {
    pub buffer: vk::Buffer,
    pub memory: vk::DeviceMemory,
    pub size: u64,
}

fn cstr(ptr: *const std::ffi::c_char) -> String {
    if ptr.is_null() {
        return String::new();
    }
    unsafe { CStr::from_ptr(ptr) }
        .to_string_lossy()
        .into_owned()
}

impl Ctx {
    /// Opens the first adapter whose name contains `target`. Refuses anything
    /// that is not an NVIDIA discrete GPU, and refuses an adapter without
    /// VK_KHR_cooperative_matrix — never silently falls back to another card.
    pub fn open(target: &str) -> Result<Self, String> {
        let entry = unsafe { ash::Entry::load() }.map_err(|e| format!("load vulkan: {e}"))?;
        let app = c"trit-coopmat";
        let app_info = vk::ApplicationInfo::default()
            .application_name(app)
            .application_version(1)
            .engine_name(app)
            .engine_version(1)
            .api_version(vk::API_VERSION_1_3);
        let ici = vk::InstanceCreateInfo::default().application_info(&app_info);
        let instance = unsafe { entry.create_instance(&ici, None) }
            .map_err(|e| format!("create_instance: {e:?}"))?;

        let pds = unsafe { instance.enumerate_physical_devices() }
            .map_err(|e| format!("enumerate_physical_devices: {e:?}"))?;

        let mut chosen = None;
        for pd in pds {
            let mut props = vk::PhysicalDeviceProperties2::default();
            unsafe { instance.get_physical_device_properties2(pd, &mut props) };
            let name = cstr(props.properties.device_name.as_ptr());
            if !name.contains(target) {
                continue;
            }
            if props.properties.vendor_id != 0x10de
                || props.properties.device_type != vk::PhysicalDeviceType::DISCRETE_GPU
            {
                return Err(format!(
                    "{name} matched {target} but is not an NVIDIA discrete GPU"
                ));
            }
            chosen = Some((pd, name, props.properties));
            break;
        }
        let (pd, name, base) = chosen.ok_or_else(|| format!("no adapter matching {target}"))?;

        let exts = unsafe { instance.enumerate_device_extension_properties(pd) }
            .map_err(|e| format!("enumerate_device_extension_properties: {e:?}"))?;
        let has = |n: &CStr| {
            exts.iter()
                .any(|e| unsafe { CStr::from_ptr(e.extension_name.as_ptr()) } == n)
        };
        if !has(vk::KHR_COOPERATIVE_MATRIX_NAME) {
            return Err("VK_KHR_cooperative_matrix is not supported on this adapter".into());
        }

        let mut subgroup = vk::PhysicalDeviceSubgroupProperties::default();
        let mut pci = vk::PhysicalDevicePCIBusInfoPropertiesEXT::default();
        let mut props2 = vk::PhysicalDeviceProperties2::default()
            .push_next(&mut subgroup)
            .push_next(&mut pci);
        unsafe { instance.get_physical_device_properties2(pd, &mut props2) };
        let subgroup_size = subgroup.subgroup_size;
        let max_shared = base.limits.max_compute_shared_memory_size;
        let max_invocations = base.limits.max_compute_work_group_invocations;
        let pci_bus = format!(
            "{:04x}:{:02x}:{:02x}.{:x}",
            pci.pci_domain, pci.pci_bus, pci.pci_device, pci.pci_function
        );

        let mut coop_feat = vk::PhysicalDeviceCooperativeMatrixFeaturesKHR::default();
        let mut feat2 = vk::PhysicalDeviceFeatures2::default().push_next(&mut coop_feat);
        unsafe { instance.get_physical_device_features2(pd, &mut feat2) };
        if coop_feat.cooperative_matrix == 0 {
            return Err("cooperativeMatrix feature is not supported".into());
        }

        let qfs = unsafe { instance.get_physical_device_queue_family_properties(pd) };
        let qf = qfs
            .iter()
            .position(|q| q.queue_flags.contains(vk::QueueFlags::COMPUTE))
            .ok_or("no compute queue family")? as u32;

        // The candidate module declares Int8, GroupNonUniform, VulkanMemoryModel
        // and CooperativeMatrixKHR. VulkanMemoryModel comes from Vulkan 1.2, so
        // it is requested through the 1.2 feature struct rather than the
        // standalone VK_KHR_vulkan_memory_model extension.
        let mut v12 = vk::PhysicalDeviceVulkan12Features::default()
            .storage_buffer8_bit_access(true)
            .shader_int8(true)
            .vulkan_memory_model(true);
        let mut coop =
            vk::PhysicalDeviceCooperativeMatrixFeaturesKHR::default().cooperative_matrix(true);
        let mut feats = vk::PhysicalDeviceFeatures2::default()
            .push_next(&mut v12)
            .push_next(&mut coop);
        let qci = [vk::DeviceQueueCreateInfo::default()
            .queue_family_index(qf)
            .queue_priorities(&[1.0f32])];
        let mut ext_names = vec![vk::KHR_COOPERATIVE_MATRIX_NAME.as_ptr()];
        let has_fault_ext = has(vk::EXT_DEVICE_FAULT_NAME);
        if has_fault_ext {
            ext_names.push(vk::EXT_DEVICE_FAULT_NAME.as_ptr());
        }
        let dci = vk::DeviceCreateInfo::default()
            .queue_create_infos(&qci)
            .enabled_extension_names(&ext_names)
            .push_next(&mut feats);
        let device = unsafe { instance.create_device(pd, &dci, None) }
            .map_err(|e| format!("create_device: {e:?}"))?;
        let queue = unsafe { device.get_device_queue(qf, 0) };

        Ok(Ctx {
            entry,
            instance,
            device,
            queue,
            qf,
            pd,
            name,
            vendor: base.vendor_id,
            device_id: base.device_id,
            device_type: base.device_type,
            api_version: base.api_version,
            driver_version: base.driver_version,
            pci_bus,
            subgroup_size,
            max_shared,
            max_invocations,
            has_fault_ext,
        })
    }

    pub fn make_buffer(&self, size: u64) -> Result<Buf, String> {
        let bci = vk::BufferCreateInfo::default()
            .size(size)
            .usage(
                vk::BufferUsageFlags::STORAGE_BUFFER
                    | vk::BufferUsageFlags::UNIFORM_BUFFER
                    | vk::BufferUsageFlags::TRANSFER_SRC
                    | vk::BufferUsageFlags::TRANSFER_DST,
            )
            .sharing_mode(vk::SharingMode::EXCLUSIVE);
        let buffer = unsafe { self.device.create_buffer(&bci, None) }
            .map_err(|e| format!("create_buffer: {e:?}"))?;
        let req = unsafe { self.device.get_buffer_memory_requirements(buffer) };
        let mp = unsafe { self.instance.get_physical_device_memory_properties(self.pd) };
        // On a discrete GPU the plain HOST_VISIBLE heap is system RAM reached
        // over PCIe. Prefer a type that is also DEVICE_LOCAL (resizable BAR) so
        // the shader reads VRAM, and only fall back when no such type exists.
        let want = vk::MemoryPropertyFlags::HOST_VISIBLE | vk::MemoryPropertyFlags::HOST_COHERENT;
        let ideal = want | vk::MemoryPropertyFlags::DEVICE_LOCAL;
        let idx = (0..mp.memory_types.len())
            .find(|i| {
                (req.memory_type_bits & (1 << i)) != 0
                    && mp.memory_types[*i].property_flags.contains(ideal)
            })
            .or_else(|| {
                (0..mp.memory_types.len()).find(|i| {
                    (req.memory_type_bits & (1 << i)) != 0
                        && mp.memory_types[*i].property_flags.contains(want)
                })
            })
            .ok_or("no host-visible coherent memory type")? as u32;
        let ai = vk::MemoryAllocateInfo::default()
            .allocation_size(req.size)
            .memory_type_index(idx);
        let memory = unsafe { self.device.allocate_memory(&ai, None) }
            .map_err(|e| format!("allocate_memory: {e:?}"))?;
        unsafe { self.device.bind_buffer_memory(buffer, memory, 0) }
            .map_err(|e| format!("bind_buffer_memory: {e:?}"))?;
        Ok(Buf {
            buffer,
            memory,
            size,
        })
    }

    pub fn write_u32(&self, b: &Buf, data: &[u32]) {
        unsafe {
            let p = self
                .device
                .map_memory(b.memory, 0, b.size, vk::MemoryMapFlags::empty())
                .expect("map_memory");
            std::ptr::copy_nonoverlapping(data.as_ptr() as *const u8, p as *mut u8, data.len() * 4);
            self.device.unmap_memory(b.memory);
        }
    }

    pub fn read_u32(&self, b: &Buf, out: &mut [u32]) {
        unsafe {
            let p = self
                .device
                .map_memory(b.memory, 0, b.size, vk::MemoryMapFlags::empty())
                .expect("map_memory");
            std::ptr::copy_nonoverlapping(
                p as *const u8,
                out.as_mut_ptr() as *mut u8,
                out.len() * 4,
            );
            self.device.unmap_memory(b.memory);
        }
    }

    /// The driver is not required to NUL-terminate a fault description, so scan
    /// the fixed-size array instead of trusting `CStr::from_ptr`.
    pub fn fault_report(&self) -> String {
        if !self.has_fault_ext {
            return "(no VK_EXT_device_fault)".into();
        }
        let d = ash::ext::device_fault::Device::new(&self.instance, &self.device);
        let f = d.fp().get_device_fault_info_ext;
        let mut counts = vk::DeviceFaultCountsEXT::default();
        let r = unsafe { f(self.device.handle(), &mut counts, std::ptr::null_mut()) };
        if r != vk::Result::SUCCESS {
            return format!("(fault count query failed: {r:?})");
        }
        let mut addrs =
            vec![vk::DeviceFaultAddressInfoEXT::default(); counts.address_info_count as usize];
        let mut vendors =
            vec![vk::DeviceFaultVendorInfoEXT::default(); counts.vendor_info_count as usize];
        let mut bin = vec![0u8; counts.vendor_binary_size as usize];
        let mut info = vk::DeviceFaultInfoEXT {
            p_address_infos: if addrs.is_empty() {
                std::ptr::null_mut()
            } else {
                addrs.as_mut_ptr()
            },
            p_vendor_infos: if vendors.is_empty() {
                std::ptr::null_mut()
            } else {
                vendors.as_mut_ptr()
            },
            p_vendor_binary_data: if bin.is_empty() {
                std::ptr::null_mut()
            } else {
                bin.as_mut_ptr() as *mut std::ffi::c_void
            },
            ..Default::default()
        };
        let mut counts2 = vk::DeviceFaultCountsEXT::default();
        let r2 = unsafe { f(self.device.handle(), &mut counts2, &mut info) };
        let bytes: Vec<u8> = info.description.iter().map(|c| *c as u8).collect();
        let end = bytes.iter().position(|b| *b == 0).unwrap_or(bytes.len());
        let desc = String::from_utf8_lossy(&bytes[..end]);
        let mut s = format!(
            "(fault description={desc:?} addresses={} vendors={} binary={})",
            counts.address_info_count, counts.vendor_info_count, counts.vendor_binary_size
        );
        if r2 == vk::Result::SUCCESS {
            for a in &addrs {
                s.push_str(&format!(
                    " [addr type={:?} reported={:#x} precision={:#x}]",
                    a.address_type, a.reported_address, a.address_precision
                ));
            }
        }
        s
    }
}
