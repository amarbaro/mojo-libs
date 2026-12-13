# vendor/faces — mojo-faces snapshot @ deea3f5

Byte copies of mojo-faces `src/faces/{onnx.mojo, nn.mojo, gpu/net.mojo, gpu/kernels.mojo, gpu/gemm16.mojo, gpu/gemm32.mojo}`
and `LICENSE` at commit deea3f5, so `scripts/ci.sh` can prove the import provenance
hermetically (the faces repo is a local sibling, not on CI runners).
2026-12-13: nightly-pointer adaptations applied to BOTH this snapshot and
`src/gpunet/` (UnsafePointer->Pointer, Pointer.unsafe_bitcast/unsafe_load/store,
DeviceContext[] field + rebind_var copy) so the tree builds on stable and nightly.
Update rule: refresh this snapshot only from a named faces commit, in the same
commit as the `src/gpunet/` refresh and the IMPORT.md record.
