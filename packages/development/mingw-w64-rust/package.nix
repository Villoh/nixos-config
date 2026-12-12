{
  lib,
  makeWrapper,
  pkgsCross,
  symlinkJoin,
}:

# MinGW cross-compiler for Rust's x86_64-pc-windows-gnu target, as ViceLauncher's source builds
# expect it: `x86_64-w64-mingw32-gcc` (plus -g++ and -ar) on PATH, with libgcc and libgcc_eh.
# nixpkgs' MinGW gcc is built with mcfgthread and does not search its thread libraries by itself
# (no pthread.h, "cannot find -lmcfgthread"), so the include and library paths are baked into the
# compiler wrappers; NIX_LDFLAGS goes last on the ld line, so -lmcfgthread follows every object
# (C++ code such as D3D12MA's std::mutex calls _MCF_mutex_lock_slow); mcfgthread, libstdc++ and libgcc are
# linked statically so the .exe needs no MinGW DLLs beside it (under Proton it exits 53 otherwise); -luuid supplies IID_IUnknown,
# which the msvc-targeted GTA VI ports (larp) reference but only link on MSVC. (mcfgthread's headers are in its dev output; C++ needs mcfgthread/gthr.h).
# Checked with a threaded Rust hello world linked for the Windows target, and with larp (Rust + D3D12MA).
let
  cross = pkgsCross.mingw-msvcrt-x86_64;
  gcc = cross.buildPackages.gcc;
  inherit (cross.windows) mcfgthreads pthreads;
in
symlinkJoin {
  name = "mingw-w64-rust-${gcc.version}";
  paths = [ gcc ];
  nativeBuildInputs = [ makeWrapper ];

  postBuild = ''
    for tool in gcc g++ cc c++; do
      rm $out/bin/x86_64-w64-mingw32-$tool
      makeWrapper ${gcc}/bin/x86_64-w64-mingw32-$tool $out/bin/x86_64-w64-mingw32-$tool \
        --set NIX_CFLAGS_COMPILE_x86_64_w64_mingw32 "-isystem ${pthreads}/include -isystem ${lib.getDev mcfgthreads}/include" \
        --set NIX_CFLAGS_LINK_x86_64_w64_mingw32 "-static-libstdc++ -static-libgcc -L${gcc.cc}/x86_64-w64-mingw32/lib" \
        --set NIX_LDFLAGS_x86_64_w64_mingw32 "-L${pthreads}/lib -L${mcfgthreads}/lib -l:libmcfgthread.a -lkernel32 -lntdll -l:libssp.a -ladvapi32 -lmsvcrt -luuid"
    done
  '';

  # Tells nixup the version is on purpose: it is nixpkgs' MinGW gcc, so it moves with nixpkgs.
  passthru.nixup.pinned = "nixpkgs' MinGW gcc; it moves when nixpkgs does";

  meta = {
    description = "MinGW-w64 gcc wired up for Rust's x86_64-pc-windows-gnu target";
    platforms = lib.platforms.linux;
  };
}
