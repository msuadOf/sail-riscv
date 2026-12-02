$[test]
function test_fli_assembly() -> unit = {
  let f10 = Fregidx(0b01010);
  assert(assembly(FLI_H(0b11101, f10)) == "fli.h f10, 65536.0");
  assert(assembly(FLI_H(0b11110, f10)) == "fli.h f10, inf");
  assert(assembly(FLI_S(0b10000, f10)) == "fli.s f10, 1.0");
  assert(assembly(FLI_D(0b00001, f10)) == "fli.d f10, min");
}
