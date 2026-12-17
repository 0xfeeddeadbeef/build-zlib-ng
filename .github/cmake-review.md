# CMake and release workflow review

**2026-12-17 | `7eec6d4f3f9f` | vendored zlib-ng 2.2.5**

The wrapper builds the intended shared library on all three architectures, but **the
release workflow cannot complete today**. Its macOS runner has retired. The last
successful release also shows two naming defects that a successful build did not catch.

Scope: [CMakeLists.txt](../CMakeLists.txt), [zlib-ng.cmake](../zlib-ng.cmake) and
[build-release.yml](workflows/build-release.yml). Vendored build metadata was used
only to check the integration. This is not a review of the compression code.

## Findings, in priority order

### 1. Blocker: the macOS job uses a retired runner

[The matrix](workflows/build-release.yml#L37) selects `macos-14`. GitHub
[retired that image on November 2, 2026](https://github.com/actions/runner-images/issues/13518).
Since [publication needs the whole build matrix](workflows/build-release.yml#L97),
the missing runner blocks releases for Windows and Linux too. `fail-fast: false`
lets the other jobs finish; it does not make a failed job optional.

Use [`macos-15` (ARM64)](https://github.com/actions/runner-images#available-images).
Set `CMAKE_OSX_DEPLOYMENT_TARGET` explicitly if compatibility with older macOS
versions matters. The published binary records `minos 14.0`; use `14.0` to
preserve that baseline rather than letting a runner upgrade choose it.

### 2. High: empty version properties produce incorrect Unix loader names

[The hashed-name branch](../CMakeLists.txt#L57) sets `VERSION` and `SOVERSION`
to empty strings. These properties are still **set**, so CMake inserts the version
separator with no version after it. The [Linux and macOS globs](workflows/build-release.yml#L36)
match both the unversioned name and the malformed versioned name.

I verified all three [v1.1.0 ZIPs](https://github.com/0xfeeddeadbeef/build-zlib-ng/releases/tag/v1.1.0)
against their published SHA-256 digests. Below, `B` means `zlib-ng-7eec6d4f3f9f`.

| Verified binary | ZIP entries | Embedded name |
| --- | --- | --- |
| ELF x86-64 | `B.so`, `B.so.` | `DT_SONAME` = `B.so.` |
| Mach-O arm64 | `B.dylib`, `B..dylib` | `LC_ID_DYLIB` = `@rpath/B..dylib` |
| PE x64 | `B.dll` | `OriginalFilename` = `zlib1.dll` (finding 3) |

Each Unix ZIP contains two byte-identical regular files, not a file and a symlink.
Filtering out the odd name **without fixing the binary** can break consumers:
a linker can record that name as a dependency even when it opened the clean name.

In the non-Windows hashed branch, **unset both properties** using the no-value
form of `set_property`. Keep `PREFIX ""` and the existing suffix override.

```cmake
set_property(TARGET zlib PROPERTY VERSION)
set_property(TARGET zlib PROPERTY SOVERSION)
```

Clearing just one is insufficient: [CMake infers the missing version from the other](https://cmake.org/cmake/help/latest/prop_tgt/VERSION.html).
Leave the ordinary, non-hashed build's versioning intact.

### 3. Medium: Visual Studio drops the Windows resource filename override

[The Windows branch](../CMakeLists.txt#L68) guards `BUILD_ZLIB_NG_RESOURCE_FILENAME`
with `$<COMPILE_LANGUAGE:RC>`. The [Visual Studio generator](https://github.com/Kitware/CMake/blob/v4.3.1/Source/cmVisualStudio10TargetGenerator.cxx#L3832)
copies the C/C++ definitions into the resource compiler settings. In a fresh
hashed x64 generation the macro was absent from `ResourceCompile`. In the
released DLL, both `InternalName` and `OriginalFilename` are `zlib1.dll`.
The file on disk has the correct name; this is a metadata defect, not a load failure.

Inside the existing Windows-only branch, make the quoted filename definition
`PRIVATE` to `zlib` without the RC language filter. Check both version-resource
fields against the actual DLL filename after installation.

### 4. Low: incremental builds can retain an old hash or project version

[The version file](../CMakeLists.txt#L3) and [Git HEAD](../CMakeLists.txt#L21)
are read at configure time. Neither appeared in the generated top-level
regeneration inputs. Reusing a build tree after a commit can therefore put new
code in a library named for the previous commit. The workflow explicitly
configures each checkout, so this is a local build issue.

Register [zlib-ng-version.txt](../zlib-ng-version.txt) in `CMAKE_CONFIGURE_DEPENDS`.
For hashed builds, document that changing commits requires reconfiguration, or
pass the intended revision through `BUILD_ZLIB_NG_SHARED_LIB_COMMIT_HASH` at
configure time. Watching `.git/HEAD` alone misses commits on the same branch.

## What is correct

- `LANGUAGES C` is appropriate. The wrapper reads `v2.2.5` as `2.2.5`, matching
  the vendored configuration. `ZLIB_COMPAT ON` selects the **zlib-compatible**
  API (1.3.1), not the native zlib-ng API. The filename hash identifies the
  wrapper checkout, not the upstream commit listed in the version file.
- [Local FetchContent and disabled tests](../zlib-ng.cmake#L5) fit the trimmed
  source tree. [Disabling GTest](../CMakeLists.txt#L45) also avoids enabling C++
  for it. The shared target and [three generated headers](../CMakeLists.txt#L80)
  match the compatibility build. Suppressing upstream install rules avoids
  duplicate installs. The ZIPs are runtime-only, not development packages.
- [Release configuration](workflows/build-release.yml#L48) covers single- and
  multi-configuration generators. Manual runs upload artifacts without publishing;
  tag pushes publish only after the matrix succeeds.

## Lower-priority cleanup

- [`Z_PREFIX ON`](../zlib-ng.cmake#L12) does not prefix exports. The vendored
  build uses [`ZLIB_SYMBOL_PREFIX`](../zlib-ng/CMakeLists.txt#L1332), which is
  empty here. Remove the misleading setting if the standard zlib ABI is intended.
- [`MSVC_WARNING_LEVEL`](../zlib-ng.cmake#L68) is not a built-in CMake directory
  property. The observed level 3 comes from the [vendored `/W3` setting](../zlib-ng/CMakeLists.txt#L200).
  The [MSVC directory edit](../zlib-ng.cmake#L56) also changes the including
  directory's options. Remove it if the standalone build has no conflicting
  charset flag. The `CLR_CMAKE_TARGET_*` branches are inactive for this matrix.

## Verification before the next tag

Use a manual run to check the fixes without publishing. Replace the
[nonempty glob check](workflows/build-release.yml#L66) with an assertion that
each ZIP contains exactly one regular file with the expected hash and suffix.
Check the binary architecture too. Require Linux `SONAME` to equal the filename,
the macOS install name to equal `@rpath/<filename>`, and both Windows resource
names to equal the DLL filename. These checks cover the packaging contract
without restoring the vendored test suite.

Evidence: [the April 7 run](https://github.com/0xfeeddeadbeef/build-zlib-ng/actions/runs/24066416802)
passed at the reviewed commit. I inspected its published binaries and separately
configured and generated Windows x64 with CMake 4.3.1 and Visual Studio 2026.
I did not rebuild the three platforms or trigger a new release.
