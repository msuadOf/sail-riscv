$[test]
function test_bf16_vector_inactive_scalar_flags() -> unit = {
  vtype = Mk_vtype(zeros());
  vtype[vsew] = 0b001;
  F_BF16(Fregidx(0b00001)) = 0x7f81;
  vr2 = zero_extend(0x3f80);
  vr4 = zero_extend(0x3f800000);
  vr5 = zeros();
  vr0 = zeros();
  let unmasked = VFWMACCBF16_VF(0b1, Vregidx(0b00010), Fregidx(0b00001), Vregidx(0b00100));
  let masked = VFWMACCBF16_VF(0b0, Vregidx(0b00010), Fregidx(0b00001), Vregidx(0b00100));
  fcsr[FRM] = 0b000;
  fcsr[FFLAGS] = 0b00001;
  vl = zeros();
  vstart = zeros();
  assert(execute(unmasked) == RETIRE_SUCCESS);
  assert(fcsr[FFLAGS] == 0b00001);

  vl = to_bits(1);
  assert(execute(masked) == RETIRE_SUCCESS);
  assert(fcsr[FFLAGS] == 0b00001);
  assert(vr4 == zero_extend(0x3f800000));
  vstart = to_bits(1);
  assert(execute(unmasked) == RETIRE_SUCCESS);
  assert(fcsr[FFLAGS] == 0b00001 & vstart == zeros());

  assert(execute(unmasked) == RETIRE_SUCCESS);
  assert(fcsr[FFLAGS] == 0b10001);
  assert(vr4 == zero_extend(0x7fc00000));
}
