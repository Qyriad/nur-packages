{
	lib,
	stdlib,
	stdenv,
	fetchFromGitHub,
	rustHooks,
	rustPlatform,
	cargo,
	versionCheckHook,
}: lib.callWith' rustPlatform ({
	fetchCargoVendor,
}: stdlib.makePackage stdenv (finalAttrs: let
	self = finalAttrs.finalPackage;
in {
	pname = "knife";
	version = "1.8.3";

	src = fetchFromGitHub {
		owner = "bl4ckr0ss3";
		repo = "knife";
		tag = "v${self.version}";
		hash = "sha256-ZGQJHjMwQHd1Hr9herM8+zM2BFflrZVz/rZFMB55cME=";
	};

	cargoDeps = fetchCargoVendor {
		inherit (self) src;
		name = lib.suffixName self "cargo-deps";
		hash = "sha256-36KJ51mOp7otWN9BcvCb8+XQhbfFL6MrpiRL9JDl3/w=";
	};

	nativeBuildInputs = rustHooks.asList ++ [
		cargo
	];

	nativeInstallCheckInputs = [
		versionCheckHook
	];

	meta = {
		homepage = "https://github.com/bl4ckr0ss3/knife";
		description = "A terminal-first reverse engineering toolkit in Rust: PE/ELF/Mach-O analysis through CLI, TUI, and MCP";
		maintainers = with lib.maintainers; [ qyriad ];
		license = with lib.licenses; [ mit ];
		sourceProvenance = with lib.sourceTypes; [ fromSource ];
		broken = lib.versionOlder cargo.version "1.88.0";
		mainProgram = "knife";
	};
}))
