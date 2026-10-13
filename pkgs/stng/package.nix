{
	lib,
	stdenv,
	stdlib,
	fetchFromGitea,
	rustPlatform,
	rustHooks,
	cargo,
	pkg-config,
	rust-jemalloc-sys,
}: lib.callWith' rustPlatform ({
	fetchCargoVendor,
}: stdlib.makePackage stdenv (final: let
	self = final.finalPackage;
in {
	pname = "stng";
	version = "1.7.1";

	src = fetchFromGitea {
		domain = "codeberg.org";
		owner = "atomdrift";
		repo = "stng";
		tag = "v${self.version}";
		hash = "sha256-aWsXBvLtU/QpuC105RK16EjR+Zk3trlNYMBFATC8Nyw=";
	};

	cargoDeps = fetchCargoVendor {
		name = lib.suffixName self "cargo-deps";
		inherit (self) src;
		hash = "sha256-xAAuGNtp/v1tnrEt7LcgCwhBJ1hrJ1pffTuC3EYyq3k=";
	};

	nativeBuildInputs = rustHooks.asList ++ [
		cargo
		pkg-config
	];

	buildInputs = [
		rust-jemalloc-sys
	];

	cargoCheckSkipTests = [
		# Requires networking.
		"sockaddr_extraction_tests::test_kimwolf_installer_ip_extraction"
		"test_goodboy_loader_detection"
		"test_flush_cache_real_file"
		"api_tests::test_extract_from_object_api"
		"api_tests::test_extract_from_object_with_preextracted_r2"
		"api_tests::test_goblin_reexport"
		"filter_tests::test_garbage_filter_enabled"
		"filter_tests::test_garbage_filter_removes_garbage"
		"extract_strings_with_options"
		# Relies on details of system binaries on macOS at least.
		"rust_binary_tests::test_self_binary_extract_from_object"
		"test_bin_ls_clean"
		"test_codesig_base64_categorization"
		"test_codesig_hash_format"
		"test_codesig_method_on_signatures"
		"test_exact_hash_count"
		"test_linkedit_section_enrichment"
		"test_only_base64_gets_codesig_hash_kind"
	];

	checkFlags = self.cargoCheckSkipTests
	|> lib.map (testPat: "--skip=${testPat}")
	;

	meta = {
		homepage = "https://codeberg.org/atomdrift/stng";
		description = "strings(1) for malware analysts - stronger, better, faster";
		maintainers = with lib.maintainers; [ qyriad ];
		license = with lib.licenses; [ asl20 ];
		sourceProvenance = with lib.sourceTypes; [ fromSource ];
		# `unsigned_is_multiple_of` was stablized in 1.87.0.
		# https://github.com/rust-lang/rust/issues/128101
		broken = lib.versionOlder cargo.version "1.87.0";
		mainProgram = "stng";
	};
}))
