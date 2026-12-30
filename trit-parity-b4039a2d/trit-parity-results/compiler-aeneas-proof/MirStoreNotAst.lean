import MirStoreSemantics

namespace MirStore

def NOT_FN : Func :=
  Func.mk 5000 [1] 0 [
      Blk.mk 0 false [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] (.switchInt (.readP ⟨17, []⟩) [(0, 4)] 3),
      Blk.mk 1 false [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] (.switchInt (.readP ⟨37, []⟩) [(0, 8)] 7),
      Blk.mk 2 false [] .unreachable,
      Blk.mk 3 false [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] (.goto 5),
      Blk.mk 4 false [(.assignP ⟨2, []⟩ .constMax)] (.goto 5),
      Blk.mk 5 false [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] (.goto 1),
      Blk.mk 6 false [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨44, []⟩) [(0, 9), (1, 10)] 2),
      Blk.mk 7 false [(.assignP ⟨0, []⟩ .constUnit)] .ret,
      Blk.mk 8 false [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] (.assertTerm (.notBool (.readP ⟨32, [(.field 1)]⟩)) 6 .uContinue),
      Blk.mk 9 false [(.assignP ⟨10, []⟩ (.constN 0))] (.goto 11),
      Blk.mk 10 false [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] (.assertTerm (.readP ⟨52, []⟩) 12 .uContinue),
      Blk.mk 11 false [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] (.switchInt (.readP ⟨58, []⟩) [(0, 17)] 16),
      Blk.mk 12 false [(.assignP ⟨47, []⟩ (.addrP ⟨48, [.deref, (.indexLocal 8)]⟩)), (.assignP ⟨10, []⟩ (.readP ⟨47, [.deref]⟩))] (.goto 11),
      Blk.mk 13 false [] (.goto 15),
      Blk.mk 14 false [(.assignP ⟨16, []⟩ .constMax)] (.goto 15),
      Blk.mk 15 false [(.assignP ⟨9, [.deref]⟩ (.bin .bitAnd (.readP ⟨12, []⟩) (.readP ⟨16, []⟩)))] (.goto 1),
      Blk.mk 16 false [(.assignP ⟨53, []⟩ (.bin .add (.readP ⟨56, []⟩) (.constN 1)))] (.goto 18),
      Blk.mk 17 false [(.assignP ⟨53, []⟩ (.readP ⟨56, []⟩))] (.goto 18),
      Blk.mk 18 false [(.assignP ⟨55, []⟩ (.bin .add (.readP ⟨8, []⟩) (.constN 1))), (.assignP ⟨54, []⟩ (.bin .eq (.readP ⟨53, []⟩) (.readP ⟨55, []⟩)))] (.switchInt (.readP ⟨54, []⟩) [(0, 14)] 13)
    ]

end MirStore
