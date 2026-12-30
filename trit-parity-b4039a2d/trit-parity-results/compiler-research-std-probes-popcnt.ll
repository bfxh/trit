; ModuleID = 'std_llvm_probe.467f530dfab9d9ab-cgu.0'
source_filename = "std_llvm_probe.467f530dfab9d9ab-cgu.0"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-linux-gnu"

; Function Attrs: noinline nounwind nonlazybind uwtable
define noundef range(i32 0, 65) i32 @count_ones_probe(i64 noundef %x) unnamed_addr #0 {
start:
  %_2 = alloca [8 x i8], align 8
  call void @llvm.lifetime.start.p0(ptr nonnull %_2)
  store i64 %x, ptr %_2, align 8
  call void asm sideeffect "", "r,~{memory}"(ptr nonnull %_2) #4, !srcloc !4
  %0 = load i64, ptr %_2, align 8, !noundef !5
  %1 = call range(i64 0, 65) i64 @llvm.ctpop.i64(i64 %0)
  %_0 = trunc nuw nsw i64 %1 to i32
  call void @llvm.lifetime.end.p0(ptr nonnull %_2)
  ret i32 %_0
}

; Function Attrs: noinline nounwind nonlazybind uwtable
define noundef zeroext i1 @opt_is_none_or_probe(i64 noundef range(i64 0, 2) %o.0, i64 %o.1) unnamed_addr #0 {
start:
  %_2 = alloca [16 x i8], align 8
  call void @llvm.lifetime.start.p0(ptr nonnull %_2)
  store i64 %o.0, ptr %_2, align 8
  %0 = getelementptr inbounds nuw i8, ptr %_2, i64 8
  store i64 %o.1, ptr %0, align 8
  call void asm sideeffect "", "r,~{memory}"(ptr nonnull %_2) #4, !srcloc !4
  %_3 = load i64, ptr %_2, align 8, !range !6, !noundef !5
  %1 = trunc nuw i64 %_3 to i1
  %_4 = load i64, ptr %0, align 8
  %2 = icmp eq i64 %_4, 7
  %not. = xor i1 %1, true
  %_0.sroa.0.0 = select i1 %not., i1 true, i1 %2
  call void @llvm.lifetime.end.p0(ptr nonnull %_2)
  ret i1 %_0.sroa.0.0
}

; Function Attrs: noinline nounwind nonlazybind uwtable
define noundef i64 @opt_map_or_probe(i64 noundef range(i64 0, 2) %o.0, i64 %o.1, i64 noundef %d) unnamed_addr #0 personality ptr @rust_eh_personality {
start:
  %_3 = alloca [16 x i8], align 8
  call void @llvm.lifetime.start.p0(ptr nonnull %_3)
  store i64 %o.0, ptr %_3, align 8
  %0 = getelementptr inbounds nuw i8, ptr %_3, i64 8
  store i64 %o.1, ptr %0, align 8
  call void asm sideeffect "", "r,~{memory}"(ptr nonnull %_3) #4, !srcloc !4
  %1 = load i64, ptr %_3, align 8, !range !6, !noundef !5
  %2 = load i64, ptr %0, align 8
  %3 = trunc nuw i64 %1 to i1
  %_0.i.i = mul i64 %2, 3
  %spec.select.i = select i1 %3, i64 %_0.i.i, i64 %d
  call void @llvm.lifetime.end.p0(ptr nonnull %_3)
  ret i64 %spec.select.i
}

; Function Attrs: noinline nounwind nonlazybind uwtable
define noundef i64 @res_unwrap_or_else_probe(i64 noundef range(i64 0, 2) %r.0, i64 noundef %r.1) unnamed_addr #0 {
start:
  %_2 = alloca [16 x i8], align 8
  call void @llvm.lifetime.start.p0(ptr nonnull %_2)
  store i64 %r.0, ptr %_2, align 8
  %0 = getelementptr inbounds nuw i8, ptr %_2, i64 8
  store i64 %r.1, ptr %0, align 8
  call void asm sideeffect "", "r,~{memory}"(ptr nonnull %_2) #4, !srcloc !4
  %_3 = load i64, ptr %_2, align 8, !range !6, !noundef !5
  %_4 = load i64, ptr %0, align 8
  %_0.sroa.0.0 = add i64 %_4, %_3
  call void @llvm.lifetime.end.p0(ptr nonnull %_2)
  ret i64 %_0.sroa.0.0
}

; Function Attrs: noinline nounwind nonlazybind uwtable
define noundef zeroext i1 @slice_all_probe(ptr noalias nofree noundef nonnull readonly align 8 captures(address, read_provenance) %s.0, i64 noundef range(i64 0, 1152921504606846976) %s.1) unnamed_addr #0 personality ptr @rust_eh_personality {
start:
  %_4 = alloca [16 x i8], align 8
  store ptr %s.0, ptr %_4, align 8
  %0 = getelementptr inbounds nuw i8, ptr %_4, i64 8
  store i64 %s.1, ptr %0, align 8
  call void asm sideeffect "", "r,~{memory}"(ptr nonnull %_4) #4, !srcloc !4
  %_5 = load i64, ptr %0, align 8, !noundef !5
  %_11.0 = load ptr, ptr %_4, align 8, !nonnull !5, !align !7, !noundef !5
  %_9.idx = shl nuw nsw i64 %_5, 3
  %_9 = getelementptr inbounds nuw i8, ptr %_11.0, i64 %_9.idx
  %_12.i1 = icmp eq i64 %_5, 0
  br i1 %_12.i1, label %_RINvXs2J_NtNtCs064SprhBD7H_4core5slice4iterINtB7_4IteryENtNtNtNtBb_4iter6traits8iterator8Iterator3allNCNvCs63fRhZLWVex_14std_llvm_probe15slice_all_probe0EB1F_.exit, label %bb13.i

bb13.i:                                           ; preds = %bb13.i, %start
  %_221.i2 = phi ptr [ %_22.i, %bb13.i ], [ %_11.0, %start ]
  %ptr.val.i = load i64, ptr %_221.i2, align 8, !noalias !8, !noundef !5
  %_0.i.not.i = icmp ne i64 %ptr.val.i, 0
  %_0.i.not.i.not = xor i1 %_0.i.not.i, true
  %_22.i = getelementptr inbounds nuw i8, ptr %_221.i2, i64 8
  %_12.i = icmp eq ptr %_22.i, %_9
  %or.cond = select i1 %_0.i.not.i.not, i1 true, i1 %_12.i
  br i1 %or.cond, label %_RINvXs2J_NtNtCs064SprhBD7H_4core5slice4iterINtB7_4IteryENtNtNtNtBb_4iter6traits8iterator8Iterator3allNCNvCs63fRhZLWVex_14std_llvm_probe15slice_all_probe0EB1F_.exit, label %bb13.i

_RINvXs2J_NtNtCs064SprhBD7H_4core5slice4iterINtB7_4IteryENtNtNtNtBb_4iter6traits8iterator8Iterator3allNCNvCs63fRhZLWVex_14std_llvm_probe15slice_all_probe0EB1F_.exit: ; preds = %bb13.i, %start
  %_12.i.lcssa = phi i1 [ true, %start ], [ %_0.i.not.i, %bb13.i ]
  ret i1 %_12.i.lcssa
}

; Function Attrs: nounwind nonlazybind uwtable
declare noundef range(i32 0, 10) i32 @rust_eh_personality(i32 noundef, i32 noundef, i64 noundef, ptr noundef, ptr noundef) unnamed_addr #1

; Function Attrs: mustprogress nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.start.p0(ptr captures(none)) #2

; Function Attrs: mustprogress nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.end.p0(ptr captures(none)) #2

; Function Attrs: mustprogress nocallback nocreateundeforpoison nofree nosync nounwind speculatable willreturn memory(none)
declare i64 @llvm.ctpop.i64(i64) #3

attributes #0 = { noinline nounwind nonlazybind uwtable "probe-stack"="inline-asm" "target-cpu"="x86-64" "target-features"="+popcnt" }
attributes #1 = { nounwind nonlazybind uwtable "probe-stack"="inline-asm" "target-cpu"="x86-64" "target-features"="+popcnt" }
attributes #2 = { mustprogress nocallback nofree nosync nounwind willreturn memory(argmem: readwrite) }
attributes #3 = { mustprogress nocallback nocreateundeforpoison nofree nosync nounwind speculatable willreturn memory(none) }
attributes #4 = { nounwind }

!llvm.module.flags = !{!0, !1, !2}
!llvm.ident = !{!3}

!0 = !{i32 8, !"PIC Level", i32 2}
!1 = !{i32 2, !"RtLibUseGOT", i32 1}
!2 = !{i32 7, !"uwtable", i32 2}
!3 = !{!"rustc version 1.102.0-nightly (739adecd4 2026-11-24)"}
!4 = !{i64 4113990260006276}
!5 = !{}
!6 = !{i64 0, i64 2}
!7 = !{i64 8}
!8 = !{!9}
!9 = distinct !{!9, !10, !"_RINvXs2J_NtNtCs064SprhBD7H_4core5slice4iterINtB7_4IteryENtNtNtNtBb_4iter6traits8iterator8Iterator3allNCNvCs63fRhZLWVex_14std_llvm_probe15slice_all_probe0EB1F_: %self"}
!10 = distinct !{!10, !"_RINvXs2J_NtNtCs064SprhBD7H_4core5slice4iterINtB7_4IteryENtNtNtNtBb_4iter6traits8iterator8Iterator3allNCNvCs63fRhZLWVex_14std_llvm_probe15slice_all_probe0EB1F_"}
