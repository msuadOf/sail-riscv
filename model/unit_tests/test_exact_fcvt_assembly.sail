$[test]
function test_exact_fcvt_assembly() -> unit = {
  let f10 = Fregidx(0b01010);
  let f11 = Fregidx(0b01011);
  let a1 = Regidx(to_bits(11));
  assert(assembly(F_UN_RM_FF_TYPE_D(f11, RM_RNE, f10, FCVT_D_S)) == "fcvt.d.s f10, f11");
  assert(assembly(F_UN_RM_XF_TYPE_D(a1, RM_RNE, f10, FCVT_D_W)) == "fcvt.d.w f10, x11");
  assert(assembly(F_UN_RM_XF_TYPE_D(a1, RM_RNE, f10, FCVT_D_WU)) == "fcvt.d.wu f10, x11");
  assert(assembly(F_UN_RM_FF_TYPE_H(f11, RM_RNE, f10, FCVT_S_H)) == "fcvt.s.h f10, f11");
  assert(assembly(F_UN_RM_FF_TYPE_H(f11, RM_RNE, f10, FCVT_D_H)) == "fcvt.d.h f10, f11");
}
