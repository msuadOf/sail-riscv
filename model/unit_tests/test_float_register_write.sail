$ifdef SYMBOLIC
// Run with isla-execute-function after generating IR with these test entries preserved.
$[test]
function test_fast_fpr_write_context() -> unit = {
  __isla_vector_fpr = true;
  mstatus[FS] = extStatus_to_bits(Initial);
  mstatus[SD] = 0b0;
  set_F_bits(Fregidx(0b00001), ones());
  assert(f1 == ones() & mstatus[FS] == extStatus_to_bits(Dirty) & mstatus[SD] == 0b1);
  mstatus[FS] = extStatus_to_bits(Clean);
  mstatus[SD] = 0b0;
  set_F(Fregno(31), zeros());
  assert(f31 == zeros() & mstatus[FS] == extStatus_to_bits(Dirty) & mstatus[SD] == 0b1);
}

$[test]
function test_fast_vpr_write_context() -> unit = {
  __isla_vector_vpr = true;
  mstatus[VS] = extStatus_to_bits(Initial);
  mstatus[SD] = 0b0;
  set_V_bits(Vregidx(0b00001), ones());
  assert(vr1 == ones() & mstatus[VS] == extStatus_to_bits(Dirty) & mstatus[SD] == 0b1);
  mstatus[VS] = extStatus_to_bits(Clean);
  mstatus[SD] = 0b0;
  set_V(Vregno(31), zeros());
  assert(vr31 == zeros() & mstatus[VS] == extStatus_to_bits(Dirty) & mstatus[SD] == 0b1);
}
$endif
