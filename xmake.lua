set_version("1.2.8")

-- Termux/Android: xmake may resolve system fmt/spdlog/abseil whose include
-- dir is $PREFIX/include. Added as `-isystem`, that dir shadows libc++'s
-- C wrappers (<string.h>, <math.h>, ...). Treat external package headers as
-- normal `-I` so the compiler keeps its own libc++ search order.
if os.getenv("PREFIX") then
    set_policy("package.include_external_headers", false)
end

-- MSVC has no gcov runtime, so only add the coverage mode where it can work.
if is_plat("windows") then
    add_rules("mode.debug", "mode.release")
else
    add_rules("mode.debug", "mode.release", "mode.coverage")
end

add_requires("doctest", "fmt", "spdlog", "nanobench")

set_languages("c++20")
add_includedirs("include")

-- ---------------------------------------------------------------------------
-- Options (mirror the CMake configuration)
-- ---------------------------------------------------------------------------
option("tests")
    set_default(true)
    set_showmenu(true)
    set_description("Build the doctest suite")

option("benchmarks")
    set_default(false)
    set_showmenu(true)
    set_description("Build the nanobench micro-benchmarks")

-- Coverage is gcov-based (GCC/Clang). MSVC has no gcov runtime, so warn instead
-- of silently pretending the build is instrumented.
if is_mode("coverage") and is_plat("windows") then
    print("warning: coverage mode requires GCC/Clang (gcov); MSVC builds will not be instrumented")
end

-- LTO for release builds
if is_mode("release") then
    if is_plat("windows") then
        add_cxflags("/GL", {force = true})
        add_ldflags("/LTCG", {force = true})
    else
        add_cxflags("-flto", {force = true})
        add_ldflags("-flto", {force = true})
    end
end

if is_plat("linux") then
    add_cxflags("-Wconversion", {force = true})
    add_syslinks("pthread")
    -- Termux/Android ships its libc++ headers under $PREFIX
    local prefix = os.getenv("PREFIX")
    if prefix then
        add_cxflags("-Wno-unused-command-line-argument", {force = true})
        add_sysincludedirs(prefix .. "/include/c++/v1", {public = true})
    end
elseif is_plat("windows") then
    add_cxflags("/EHsc /utf-8 /W4 /WX /wd4702", {force = true})
end

-- ---------------------------------------------------------------------------
-- Library target
-- ---------------------------------------------------------------------------
target("LdsGen")
    set_kind("static")
    add_headerfiles("include/(ldsgen/**.hpp)")
    add_includedirs("include", {public = true})
    add_rules("utils.install.cmake_importfiles")
    add_files("source/*.cpp")
    add_packages("fmt", "spdlog")

-- ---------------------------------------------------------------------------
-- Tests
-- ---------------------------------------------------------------------------
if has_config("tests") then
    target("test_ldsgen")
        add_deps("LdsGen")
        add_files("test/source/*.cpp")
        add_packages("doctest", "fmt", "spdlog")
        add_tests("default")
end

-- ---------------------------------------------------------------------------
-- Benchmarks: one target per bench/*.cpp, matching the CMake glob
-- ---------------------------------------------------------------------------
if has_config("benchmarks") then
    target("bench_sphere")
        add_deps("LdsGen")
        add_files("bench/BM_sphere.cpp")
        add_packages("nanobench", "fmt", "spdlog")

    target("bench_all")
        add_deps("LdsGen")
        add_files("bench/BM_all.cpp")
        add_packages("nanobench", "fmt", "spdlog")
end

-- ---------------------------------------------------------------------------
-- Examples
-- ---------------------------------------------------------------------------
target("verify_basic")
    add_deps("LdsGen")
    add_files("examples/verify_basic.cpp")
    add_packages("fmt", "spdlog")

target("verify_sphere")
    add_deps("LdsGen")
    add_files("examples/verify_sphere.cpp")
    add_packages("fmt", "spdlog")
