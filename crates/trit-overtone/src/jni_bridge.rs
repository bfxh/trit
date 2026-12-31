//! JNI entry points for Android (`dev.fmnr.hub.OvertoneNative`).
//!
//! The Java/Kotlin side only needs:
//!   external fun enhanceFile(input: String, output: String,
//!                            weights: String, config: String,
//!                            steps: Int, seed: Long): Int
//!   external fun version(): String
//!
//! `enhanceFile` returns 0 on success and -1 on failure (throws a Java
//! RuntimeException with the Rust error message).

use crate::pipeline::{self, Options};
use candle_core::DType;
use jni::objects::{JClass, JString};
use jni::sys::{jint, jlong, jstring};
use jni::JNIEnv;

fn java_string(env: &mut JNIEnv, s: &JString) -> std::result::Result<String, String> {
    env.get_string(s)
        .map(|v| v.into())
        .map_err(|e| format!("JNI string conversion failed: {e}"))
}

#[no_mangle]
pub extern "system" fn Java_dev_fmnr_hub_OvertoneNative_enhanceFile(
    mut env: JNIEnv,
    _class: JClass,
    input: JString,
    output: JString,
    weights: JString,
    config: JString,
    steps: jint,
    seed: jlong,
) -> jint {
    let res = (|| -> std::result::Result<(), String> {
        let input = java_string(&mut env, &input)?;
        let output = java_string(&mut env, &output)?;
        let weights = java_string(&mut env, &weights)?;
        let config = java_string(&mut env, &config)?;
        let opts = Options {
            steps: if steps > 0 { steps as usize } else { 2 },
            seed: seed as u64,
            max_seconds: None,
            dtype: DType::F32,
            jobs: 0,
            builtin_codec: true,
            ..Default::default()
        };
        pipeline::process_file(&input, &output, &weights, &config, &opts)
            .map_err(|e| e.to_string())
    })();
    match res {
        Ok(()) => 0,
        Err(msg) => {
            let _ = env.throw_new("java/lang/RuntimeException", &msg);
            -1
        }
    }
}

#[no_mangle]
pub extern "system" fn Java_dev_fmnr_hub_OvertoneNative_version(
    env: JNIEnv,
    _class: JClass,
) -> jstring {
    env.new_string(crate::VERSION)
        .map(|s| s.into_raw())
        .unwrap_or(std::ptr::null_mut())
}