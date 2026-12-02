$[test]
function test_vector_fp_width() -> unit = {
  vtype = Mk_vtype(zeros());
  fcsr[FRM] = 0b000;
  let vd = Vregidx(0b00100);
  let vs2 = Vregidx(0b00010);
  let vs1 = Vregidx(0b00110);
  let fs1 = Fregidx(0b00001);
  // Arithmetic does not have FP8 operands.
  assert(execute(FVVTYPE(FVV_VADD, 0b1, vs2, vs1, vd)) == Illegal_Instruction());
  assert(execute(FWVVTYPE(FWVV_VADD, 0b1, vs2, vs1, vd)) == Illegal_Instruction());
  // Integer operands can still be eight bits in width-changing conversions.
  vl = zeros();
  vstart = zeros();
  assert(execute(VFWUNARY0(0b1, vs2, FWV_CVT_F_X, vd)) == RETIRE_SUCCESS);
  assert(execute(VFNUNARY0(0b1, vs2, FNV_CVT_X_F, vd)) == RETIRE_SUCCESS);

  // BF16 instructions require SEW=16, even when invoked without the decoder.
  vtype[vsew] = 0b010;
  assert(execute(VFNCVTBF16_F_F_W(0b1, vs2, vd)) == Illegal_Instruction());
  assert(execute(VFWCVTBF16_F_F_V(0b1, vs2, vd)) == Illegal_Instruction());
  assert(execute(VFWMACCBF16_VV(0b1, vs2, vs1, vd)) == Illegal_Instruction());
  assert(execute(VFWMACCBF16_VF(0b1, vs2, fs1, vd)) == Illegal_Instruction());
  // SEW=16 decodes, but widening LMUL=8 would require EMUL=16.
  vtype[vsew] = 0b001;
  vtype[vlmul] = 0b011;
  assert(execute(VFWMACCBF16_VF(0b1, Vregidx(0b00000), fs1, Vregidx(0b10000))) == Illegal_Instruction());
}
