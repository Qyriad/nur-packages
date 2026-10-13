{
	lib ? import <nixpkgs/lib>,
}: lib.makeExtensible (self: let
	inherit (builtins) typeOf;

	importChild = file: import file { inherit lib self; };

	childExports = [
		./derivations.nix
		./fixed-points.nix
		./override-attrs.nix
		./strings.nix
		./arguments.nix
	]
	|> lib.map importChild
	|> lib.mergeAttrsList;

	inherit (self.arguments) validateArg mkHint optionalErrorContext;

in childExports // {
	ansi = importChild ./ansi.nix;

	commonVersions = importChild ./common-versions.nix;

	arguments = importChild ./arguments.nix;

	/** Takes the result of a `builtins.tryEval` invocation, and a fallback value.
	 *
	 * If the `tryEval` succeeded, return its value. Otherwise, return `fallback`.
	 */
	tryResOr = { success, value }: fallback: if success then value else fallback;
	/** Same as `tryResOr` but with opposite argument order. */
	tryResFallback = fallback: { success, value }: if success then value else fallback;

	headOr = fallback: list:
		assert lib.isList list;
		if lib.length list != 0 then (
			lib.head list
		) else (
			fallback
		)
	;

	notNull = value: value != null;

	/** True if the value is null, empty string, empty list, or empty attrset. */
	isEmpty = value: value == null || value == "" || value == [ ] || value == { };
	/** True if the value has data for its type: non-empty list, non-empty string, non-empty attrs. */
	isNonEmpty = value: value != null && value != "" && value != [ ] && value != { };

	optionalDefault = cond: valueIfTrue: let
		fnByType = {
			list = lib.optionals;
			set = lib.optionalAttrs;
			string = lib.optionalString;
		};
		valueType = typeOf valueIfTrue;
		fn = fnByType.${valueType}
			or (throw "no known lib.optional-type function for type: ${valueType}");
	in fn cond valueIfTrue;

	/** Inserts to the start elements from list `elems` which are not present in list `base`.

		Duplicate elements in `elems` are considered present after the first instance,
		or, isomorphically, `elems` is deduplicated before insertion.
		The order of `elems` is preserved.

		# Inputs

		`elems`

		: List of elements, each to conditionally prepend. Deduplicated.

		The type of `elems` is eagerly checked.

		`baseList`

		: List to be compared against and inserted into.
		Duplicates *already* present in this list are preserved.
		If all elements of `elems` are already present in `baseList`,
		then `baseList` is returned unmodified.

		The type of `baseList` is eagerly checked.

		# Type

		```
		prependMissingElems :: [a] -> [a] -> [a]
		```
	*/
	prependMissingElems =
		elems: assert lib.isList elems;
		base: assert lib.isList base;
	let
		difference = lib.subtractLists base elems;
	in lib.unique difference ++ base;

	/** Inserts to the end elements from list `elems` which are not present in list `base`.

		Duplicate elements in `elems` are considered present after the first instance,
		or, isomorphically, `elems` is deduplicated before insertion.

		# Inputs

		`elems`

		: List of elements, each to conditionally append. Deduplicated.

		The type of `elems` is eagerly checked.

		`baseList`

		: List to be compared against and inserted into.
		Duplicates *already* preseent in this list are preserved.
		If all elements of `elems` are already present in `baseList`,
		then `baseList` is returned unmodified.

		The type of `baseList` is eagerly checked.

		# Type

		```
		appendMissingElems :: [a] -> [a] -> [a]
		```
	*/
	appendMissingElems =
		elems: assert lib.isList elems;
		base: assert lib.isList base;
	let
		difference = lib.subtractLists base elems;
	in base ++ lib.unique difference ++ base;

	/** Same as `lib.optionalDrvAttr` but a better name. */
	orNull = cond: valueIfTrue: if cond then valueIfTrue else null;

	/** Convert a boolean to a string, using the strings "yes" and "no" */
	boolToYesNo = b: if b then "yes" else "no";

	attrCount = attrs: attrs |> lib.attrNames |> lib.length;

	/** Extract an attrset of the form { inherit foo; type = bar; } */
	unpackTypedPair = { type, ... } @ attrs: assert self.attrCount attrs == 2; let
		withoutType = lib.removeAttrs attrs [ "type" ];
		value = lib.attrsToList withoutType |> lib.head;
	in {
		inherit type value;
	};

	/** Turns every isFoo predicate on a stdenv platform into a partial application of
	 * of `optionalDefault`, with a name of the form `optionalFoo`.
	 */
	mkPlatformPredicates = plat: let
		# All the `hostPlatform.isLinux`-like attrs.
		platPredicates = lib.filterAttrs (name: _: lib.hasPrefix "is" name) plat;
	in platPredicates |> lib.mapAttrs' (name: value: {
		name = "optional${lib.removePrefix "is" name}";
		value = self.optionalDefault value;
	});

	mkPlatformGetters = plat: {
		getLibrary = drv: name:
			assert lib.isDerivation drv;
			assert lib.isString name;
			"${lib.getLib drv}/lib/lib${name}${plat.extensions.library}";
		getSharedLibrary = drv: name:
			assert lib.isDerivation drv;
			assert lib.isString name;
			"${lib.getLib drv}/lib/lib${name}${plat.extensions.sharedLibrary}";
		getStaticLibrary = drv: name:
			assert lib.isDerivation drv;
			assert lib.isString name;
			"${lib.getLib drv}/lib/lib${name}${plat.extensions.staticLibrary}";
	};

	importCall = functionOrFile: if lib.isFunction functionOrFile then
		functionOrFile
	else
		import functionOrFile
	;

	/** Invokes `scope.callPackage f explicitArgs`, but takes a callback
	 * to modify the result.
	 *
	 * - `f` is a `package.nix`-style function (or path to a function), whose
	 * call will be hooked.
	 *
	 * - `scope` is a "scope" attrset, whose `callPackage` attr will be used
	 * to hook and call `f`.
	 *
	 * - `explicitArgs` is an optional attrset used to add or override
	 * arguments from `scope`.
	 *
	 * - `hook` should be a function of the form `hook = f: args: …`.
	 * It is called with the same function `scope.callPackage` will call as `f`,
	 * and the arguments `scope.callPackage` will pass it as `args`.
	 */
	hookCallPackage = {
		f,
		scope,
		explicitArgs ? { },
		hook,
	}: let
		# Create a function that callPackage will inspect as having the same arguments as `f`,
		# but instead of returning what `f` returns, it'll call `hook` with the resolved function
		# and the arguments that `scope.callPackage` would give it, and then return an attrset with
		# `__hookResult` set to the return value of that hook call.
		# After `scope.callPackage mirrored explicitArgs`, we'll get the attrset containing
		# `__hookResult`, which will also have `.override` and `.overrideDerivation`, added
		# by `lib.mkOverrideable`. We extract out `__hookResult` to bypass that mechanism.
		# This is more robust than doing something like `removeAttrs`, since
		# 1) `hook` could return something other than an attrset, and
		# 2) `hook` could return an attrset that already *has* `.override`/`.overrideDerivation`.
		mirrorFrom = self.importCall f;
		applyHook = args: {
			__hookResult = hook mirrorFrom args;
		};
		mirrored = lib.mirrorFunctionArgs mirrorFrom applyHook;
	in (scope.callPackage mirrored explicitArgs).__hookResult;

	/** Gets the "effective arguments" if `f` were called with `scope.callPackage f explicitArgs`. */
	getCallPackageArgs = {
		f,
		scope,
		explicitArgs ? { },
	}: self.hookCallPackage {
		inherit f scope explicitArgs;
		hook = lib.const lib.id;
	};

	/** Calls `scope.callPackage f explicitArgs`, but bypasses `lib.mkOverrideable`.
	 * Unlike `autocallWith`, this uses the entire resolution logic from `scope`.
	 *
	 * That means that `scope` must be a *scope* attrset, with a `callPackage` attr.
	 */
	cleanCallPackage = {
		f,
		scope,
		explicitArgs ? { },
	}: self.hookCallPackage {
		inherit f scope explicitArgs;
		hook = lib.id;
	};

	# A reimplementation of lib.callPackageWith tht doesn't lib.mkOverrideable the result.
	autocallWith = import ./autocall-with.nix { inherit lib; };

	# Autocall with no explicit args. Handy for inline destructring.
	callWith' =
		# An experiment for argument validation error messages.
		# Let's see how this goes.
		from: assert validateArg "callWith'" "from" (
			(assert lib.isAttrs from; true)
			|> optionalErrorContext (lib.isList from) (mkHint ''
				`lib.callWith'` takes a single attrset; did you mean `lib.callWith`?
			'')
		);
		f: assert validateArg "callWith'" "f" (
			(assert lib.isFunction f; true)
		); (
			self.autocallWith from f { }
		);

	# Autocall with no explicit args, from a list of attrsets.
	# Handy for inline destructuring.
	callWith =
		# An experiment for argument validation error messages.
		# Let's see how this goes.
		fromList: assert validateArg "callWith" "fromList" (
			(assert lib.isList fromList; true)
			|> optionalErrorContext (lib.isAttrs fromList) (mkHint ''
				`lib.callWith takes a list of attrsets; did you mean `lib.callWith'`?
			'')
		);
		f: assert validateArg "callWith" "f" [
			(assert lib.isFunction f; true)
		];
	let
		foldAttrList = lib.foldl lib.mergeAttrs { };
		finalFrom = foldAttrList fromList;
	in self.callWith' finalFrom f;

	/** The naïve version is:
		suffixName = pkg: suffix: "${pkg.pname}-${suffix}-${pkg.version}";
	 * This version is resilient against packages with `name` only.
	 */
	suffixName = { ... }@pkg: suffix: let
		pname = lib.getName pkg;
		version = lib.getVersion pkg;
	in self.concatNonemptyStringsSep "-" [
		pname
		suffix
		version
	];

	/** Uses an eval-time impure fetch to attempt to build a package derivation
	 * from the latest version of its source. Probably won't work a lot of the time!
	 */
	mkHeadFetch = {
		self,
		headRef ? "main",
		extraAttrs ? lib.const { },
	}: self.overrideAttrs (final: prev: extraAttrs final // {
		# We override `name` instead of `version` to not mess up tests.
		name = prev.name or "${final.pname}-${final.version}" + "-HEAD";
		src = fetchTarball (prev.src.override {
			rev = "refs/heads/${headRef}";
			tag = null;
		}).url;
	});

	/** Like `mkHeadFetch`, but `extraAttrs` and all arguments are inline.
	 * Takes the derivation, and an attrset or fixpoint attrset.
	 */
	mkHeadFetch' = {
		overrideAttrs,
		...
	}: fpAttrs: overrideAttrs (final: prev: let
		self = final.finalPackage;
		headRef = self.headRef or "main";
		attrs = if lib.isFunction fpAttrs then fpAttrs self else fpAttrs;
	in attrs // {
		# We override `name` instead of `version` to not mess up tests.
		name = prev.name or "${final.pname}-${final.version}" + "-HEAD";
		src = fetchTarball (prev.src.override {
			rev = "refs/heads/${headRef}";
			tag = null;
		}).url;
	});

	/** Join a list of string-like values with forward slashes. */
	joinPaths = list: lib.strings.concatStringsSep "/" list;

	/**
	f: should be a function that accepts two arguments and returns a list to be
	concatenated with the accumulator.
	*/
	foldlAttrsToList = f: attrset:
		lib.foldlAttrs (acc: name: value:
			assert lib.isList acc;
			acc ++ (f name value)
		) [ ] attrset;

	foldlAttrsToList' = lib.flip self.foldlAttrsToList;

	# FIXME: this really needs a better name.
	concatMapAttrsToAttrs = f: attrs: lib.concatMap f (lib.attrsToList attrs) |> lib.listToAttrs;

	/** Splat a list as function application arguments. */
	splat = argList: f: lib.foldl' (acc: item: acc item) f argList;

	/** Given a function to apply to, splat a list as application arguments. */
	splatTo = f: argList: lib.foldl' (acc: item: acc item) f argList;

	foldToList = list: f: lib.foldl' f [ ] list;

	removeAttrsCalled = namesToRemove: { ... }@attrs: let
		names = lib.toList namesToRemove;
	in (
		assert lib.all lib.isString names;
		builtins.removeAttrs attrs names
	);

	/** Fallable alternative to <nixpkgs> syntax.
	 * Returns the path if found, or null if not.
	 */
	tryLookupPath = lookupPath: let
		# This covers both pure evaluation mode and the path not being in nixPath.
		tried = builtins.tryEval (
			builtins.findFile builtins.nixPath lookupPath
		);
	in self.tryResOr tried null;

	/** Fallable alternative to <nixpkgs> syntax.
	 * Returns the path if found, or `fallback` if not.
	 */
	lookupPathOr = lookupPath: fallback: let
		tried = self.tryLookupPath lookupPath;
	in if tried != null then tried else fallback;

	/** Ensure a flakeref is in its attrset representation, converting a
	 * URL-like flakeref to its attrset form if need be.
	 */
	explodeFlakeRef = flakeRef: if lib.isStringLike flakeRef then
		builtins.parseFlakeRef (toString flakeRef)
	else if lib.isAttrs flakeRef then
		flakeRef
	else throw "normalizeFlakeRef: invalid argument type ${typeOf flakeRef}";

	/**
	 * Shortcut for `builtins.parseFlakeRef` into `builtins.fetchTree`.
	 *
	 * - `flakeRef` is a flakeref either in URL-like syntax or attrset representation.
	 * See `nix3-flake(1)` for what that means.
	 */
	fetchFlakeRef = flakeRef: lib.pipe flakeRef [
		self.explodeFlakeRef
		builtins.fetchTree
	];

	mkOptionalFeaturesDesc = {
		...
	} @ attrs: attrs
	|> lib.mapAttrsToList (name: value: if value != null then "with ${name}" else "without ${name}")
	|> lib.concatStringsSep (", ");

	/** Perform module-system type checking and resolving on a single option value. */
	typeCheck = loc: option: value:
		assert lib.isOptionType option;
		assert lib.isList loc;
		assert lib.all lib.isString loc;
	let
		inlineModule = {
			inherit value;
			file = "«inline»";
		};
		merged = lib.modules.mergeDefinitions loc option [ inlineModule ];
	in merged.mergedValue;
})
