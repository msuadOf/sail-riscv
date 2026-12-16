// =======================================================================================
// This Sail RISC-V architecture model, comprising all files and
// directories except where otherwise noted is subject the BSD
// two-clause license in the LICENSE file.
//
// SPDX-License-Identifier: BSD-2-Clause
// =======================================================================================


// permission checks

private function pmpCheckRWX(ent : Pmpcfg_ent, access : MemoryAccessType(mem_payload)) -> bool =
  match access {
    Load(_)             => ent[R] == 0b1,
    LoadReserved(_)     => ent[R] == 0b1,
    Store(_)            => ent[W] == 0b1,
    StoreConditional(_) => ent[W] == 0b1,
    Atomic(_)           => ent[R] == 0b1 & ent[W] == 0b1,
    InstructionFetch()  => ent[X] == 0b1,

    // TODO: "If neither a load instruction nor store instruction is
    // permitted to access the physical addresses, but an instruction
    // fetch is permitted to access the physical addresses, whether a
    // cache-block management instruction is permitted to access the
    // cache block is UNSPECIFIED."
    CacheAccess(CB_manage(_))   => ent[R] == 0b1 | ent[W] == 0b1,

    CacheAccess(CB_zero())      => ent[W] == 0b1,
    CacheAccess(CB_prefetch(p)) => match p {
      PREFETCH_I => ent[X] == 0b1,
      PREFETCH_R => ent[R] == 0b1,
      PREFETCH_W => ent[W] == 0b1,
    },
  }


private function pmpCheckPermissions(
  cfg : Pmpcfg_ent,
  access : MemoryAccessType(mem_payload),
  priv : Privilege,
) -> option(ExceptionType) =
  if pmpCheckRWX(cfg, access) | (priv == Machine & not(pmpLocked(cfg)))
  then None()
  else Some(accessFaultFromAccessType(access))

// A single grain cannot partially overlap a region. Compare in words for
// NA4/NAPOT so RV32 retains both high bits of the 34-bit physical address.
private function pmpMatchGrain(
  word_addr : xlenbits,
  addr : xlenbits,
  below_lower : bool,
  below_upper : bool,
  cfg : Pmpcfg_ent,
) -> bool =
  match pmpAddrMatchType_encdec(cfg[A]) {
    OFF => false,
    TOR => not(below_lower) & below_upper,
    NA4 => {
      assert(sys_pmp_grain < 1, "NA4 cannot be selected when PMP grain G >= 1.");
      word_addr == addr
    },
    NAPOT => {
      let a = pmpNAPOTAddr(addr);
      // Wrapping addition makes the all-ones encoding match every word.
      let mask = a ^ (a + 1);
      ((word_addr ^ a) & ~(mask)) == zeros()
    },
  }

private enum pmpAddrMatch = {PMP_NoMatch, PMP_PartialMatch, PMP_Match}

// Given a right-open interval [begin, end_), return whether [addr, addr+width)
// is contained fully within it (PMP_Match), doesn't overlap at all (PMP_NoMatch)
// or partially intersects it (PMP_PartialMatch).
private function pmpRangeMatch(
  begin : nat,
  end_ : nat,
  addr : nat,
  width : nat,
) -> pmpAddrMatch =
  if      (addr + width <= begin) | (end_ <= addr)
  then    PMP_NoMatch
  else if (begin <= addr) & (addr + width <= end_)
  then    PMP_Match
  else    PMP_PartialMatch

private function pmpMatchAddr(
  Physaddr(addr) : physaddr,
  width : xlenbits,
  idx : range(0, 63),
  ent : Pmpcfg_ent,
) -> pmpAddrMatch = {
  let addr = unsigned(addr);
  let width = unsigned(width);
  let G = sys_pmp_grain;
  match pmpAddrMatchType_encdec(ent[A]) {
    OFF => PMP_NoMatch,
    TOR => {
      // "If PMP entry [i]'s A field is set to TOR, the entry matches
      //  any address y such that pmpaddr[i-1] <= y < pmpaddr[i]"
      // "If pmpaddr[i-1] >= pmpaddr[i] and pmpcfg[i].A=TOR, then PMP entry i matches no addresses."
      let pmpaddr = pmpTORAddr(pmpaddr_n[idx]);
      let prev_pmpaddr : xlenbits = if idx > 0 then pmpReadAddrReg(idx - 1) else zeros();
      if prev_pmpaddr >=_u pmpaddr
      then PMP_NoMatch
      else pmpRangeMatch(unsigned(prev_pmpaddr) * 4, unsigned(pmpaddr) * 4, addr, width)
    },
    NA4 => {
      // NA4 is not selectable when the PMP grain G >= 1. See pmpWriteCfg().
      assert(G < 1, "NA4 cannot be selected when PMP grain G >= 1.");
      // Match a 4-byte region.
      let begin = unsigned(pmpaddr_n[idx]) * 4;
      pmpRangeMatch(begin, begin + 4, addr, width)
    },
    NAPOT => {
      let pmpaddr = pmpNAPOTAddr(pmpaddr_n[idx]);
      // Example pmpaddr: 0b00010101111
      //                          ^--- last 0 dictates region size & alignment
      let mask = pmpaddr ^ (pmpaddr + 1);
      // pmpaddr + 1:     0b00010110000
      // mask:            0b00000011111
      // ~mask:           0b11111100000
      let begin_words = unsigned(pmpaddr & (~(mask)));
      // mask + 1:        0b00000100000
      let end_words = begin_words + unsigned(mask) + 1;
      pmpRangeMatch(begin_words * 4, end_words * 4, addr, width)
    },
  }
}

// priority checks

function pmpCheck forall 'n, 0 < 'n <= max_mem_access . (
  addr : physaddr,
  width : int('n),
  access : MemoryAccessType(mem_payload),
  priv : Privilege,
) -> option(ExceptionType) = {

  if sys_pmp_count == 0 then return None();

  let width : xlenbits = to_bits(width);
  let Physaddr(addr_bits) = addr;
  let shift : int = sys_pmp_grain + 2;
  let first_ext = 0b0 @ addr_bits;
  let last_ext = first_ext + zero_extend(width) - 1;
  let same_grain : bool =
    if shift >= length(first_ext) then false
    else (first_ext >> shift) == (last_ext >> shift);

  // TODO for accesses of type CacheAccess:
  //
  // The CMO extensions impose the following constraints on the
  // physical addresses in a given cache block: "The PMP access control
  // bits shall be the same for all physical addresses in the cache
  // block, and if write permission is granted by the PMP access
  // control bits, read permission shall also be granted."

  if same_grain then {
    let word_addr : xlenbits = trunc(addr_bits >> 2);
    let q : xlenbits = trunc(first_ext >> shift);
    let G = sys_pmp_grain;
    // The first TOR lower bound is zero. A preceding NAPOT entry already
    // covers any difference between its CSR readback and the TOR boundary.
    var below_lower : bool = false;
    foreach (i from 0 to sys_pmp_usable_count - 1) {
      let cfg = pmpcfg_n[i];
      let raw = pmpaddr_n[i];
      let upper : xlenbits = if G >= xlen then zeros() else raw >> G;
      let below_upper = q <_u upper;
      if pmpMatchGrain(word_addr, raw, below_lower, below_upper, cfg)
      then return pmpCheckPermissions(cfg, access, priv);
      below_lower = below_upper;
    }
  } else {
    foreach (i from 0 to sys_pmp_usable_count - 1) {
      let cfg = pmpcfg_n[i];
      match pmpMatchAddr(addr, width, i, cfg) {
        PMP_NoMatch      => (),
        PMP_PartialMatch => return Some(accessFaultFromAccessType(access)),
        PMP_Match        => return pmpCheckPermissions(cfg, access, priv),
      };
    }
  };
  if priv == Machine then None() else Some(accessFaultFromAccessType(access))
}

function reset_pmp() -> unit = {
  foreach (i from 0 to 63) {
    // On reset the PMP register's A and L bits are set to 0 unless the platform
    // mandates a different value.
    pmpcfg_n[i] = [pmpcfg_n[i] with A = pmpAddrMatchType_encdec(OFF), L = 0b0];
  };
}
