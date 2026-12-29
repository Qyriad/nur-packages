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
	pname = "";
	version = "";

	src = fetchFromGitHub {
		owner = "";
		repo = "";
		tag = "v${self.version}";
		hash = lib.fakeHash;
	};

	cargoDeps = fetchCargoVendor {
		inherit (self) src;
		name = lib.suffixName self "cargo-deps";
		hash = lib.fakeHash;
	};

	nativeBuildInputs = rustHooks.asList ++ [
		cargo
	];

	nativeInstallCheckInputs = [
		versionCheckHook
	];

	meta = {
		homepage = "";
		description = "";
		maintainers = with lib.maintainers; [ qyriad ];
		#license = with lib.licenses; [ ];
		sourceProvenance = with lib.sourceTypes; [ fromSource ];
		#broken = lib.versionOlder cargo.version "";
		#mainProgram = "";
	};
}))
