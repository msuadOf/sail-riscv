$[test]
function test_bf16_assembly() -> unit = {
  let vd = Vregidx(0b00100);
  let vs2 = Vregidx(0b00010);
  let vs1 = Vregidx(0b00110);
  let f10 = Fregidx(0b01010);
  let f11 = Fregidx(0b01011);
  assert(assembly(VFNCVTBF16_F_F_W(0b1, vs2, vd)) == "vfncvtbf16.f.f.w v4, v2");
  assert(assembly(VFWCVTBF16_F_F_V(0b0, vs2, vd)) == "vfwcvtbf16.f.f.v v4, v2, v0.t");
  assert(assembly(VFWMACCBF16_VV(0b0, vs2, vs1, vd)) == "vfwmaccbf16.vv v4, v6, v2, v0.t");
  assert(assembly(VFWMACCBF16_VF(0b1, vs2, f10, vd)) == "vfwmaccbf16.vf v4, f10, v2");
  assert(assembly(FCVT_S_BF16(f11, RM_RNE, f10)) == "fcvt.s.bf16 f10, f11");
  assert(assembly(FCVT_S_BF16(f11, RM_DYN, f10)) == ".insn r 0x53, 7, 0x20, f10, f11, x6");
}
