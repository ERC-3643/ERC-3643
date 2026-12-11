// SPDX-License-Identifier: GPL-3.0
//
//                                             :+#####%%%%%%%%%%%%%%+
//                                         .-*@@@%+.:+%@@@@@%%#***%@@%=
//                                     :=*%@@@#=.      :#@@%       *@@@%=
//                       .-+*%@%*-.:+%@@@@@@+.     -*+:  .=#.       :%@@@%-
//                   :=*@@@@%%@@@@@@@@@%@@@-   .=#@@@%@%=             =@@@@#.
//             -=+#%@@%#*=:.  :%@@@@%.   -*@@#*@@@@@@@#=:-              *@@@@+
//            =@@%=:.     :=:   *@@@@@%#-   =%*%@@@@#+-.        =+       :%@@@%-
//           -@@%.     .+@@@     =+=-.         @@#-           +@@@%-       =@@@@%:
//          :@@@.    .+@@#%:                   :    .=*=-::.-%@@@+*@@=       +@@@@#.
//          %@@:    +@%%*                         =%@@@@@@@@@@@#.  .*@%-       +@@@@*.
//         #@@=                                .+@@@@%:=*@@@@@-      :%@%:      .*@@@@+
//        *@@*                                +@@@#-@@%-:%@@*          +@@#.      :%@@@@-
//       -@@%           .:-=++*##%%%@@@@@@@@@@@@*. :@+.@@@%:            .#@@+       =@@@@#:
//      .@@@*-+*#%%%@@@@@@@@@@@@@@@@%%#**@@%@@@.   *@=*@@#                :#@%=      .#@@@@#-
//      -%@@@@@@@@@@@@@@@*+==-:-@@@=    *@# .#@*-=*@@@@%=                 -%@@@*       =@@@@@%-
//         -+%@@@#.   %@%%=   -@@:+@: -@@*    *@@*-::                   -%@@%=.         .*@@@@@#
//            *@@@*  +@* *@@##@@-  #@*@@+    -@@=          .         :+@@@#:           .-+@@@%+-
//             +@@@%*@@:..=@@@@*   .@@@*   .#@#.       .=+-       .=%@@@*.         :+#@@@@*=:
//              =@@@@%@@@@@@@@@@@@@@@@@@@@@@%-      :+#*.       :*@@@%=.       .=#@@@@%+:
//               .%@@=                 .....    .=#@@+.       .#@@@*:       -*%@@@@%+.
//                 +@@#+===---:::...         .=%@@*-         +@@@+.      -*@@@@@%+.
//                  -@@@@@@@@@@@@@@@@@@@@@@%@@@@=          -@@@+      -#@@@@@#=.
//                    ..:::---===+++***###%%%@@@#-       .#@@+     -*@@@@@#=.
//                                           @@@@@@+.   +@@*.   .+@@@@@%=.
//                                          -@@@@@=   =@@%:   -#@@@@%+.
//                                          +@@@@@. =@@@=  .+@@@@@*:
//                                          #@@@@#:%@@#. :*@@@@#-
//                                          @@@@@%@@@= :#@@@@+.
//                                         :@@@@@@@#.:#@@@%-
//                                         +@@@@@@-.*@@@*:
//                                         #@@@@#.=@@@+.
//                                         @@@@+-%@%=
//                                        :@@@#%@%=
//                                        +@@@@%-
//                                        :#%%=
//

pragma solidity 0.8.17;

import { Test } from "@forge-std/Test.sol";
import { ClaimIssuer } from "@onchain-id/solidity/contracts/ClaimIssuer.sol";
import { Identity } from "@onchain-id/solidity/contracts/Identity.sol";
import { IdFactory } from "@onchain-id/solidity/contracts/factory/IdFactory.sol";
import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";
import { IdentityProxy } from "@onchain-id/solidity/contracts/proxy/IdentityProxy.sol";
import { ImplementationAuthority } from "@onchain-id/solidity/contracts/proxy/ImplementationAuthority.sol";
import { ECDSA } from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";

import { DefaultCompliance } from "contracts/compliance/legacy/DefaultCompliance.sol";
import { ModularCompliance } from "contracts/compliance/modular/ModularCompliance.sol";
import { TestModule } from "contracts/compliance/modular/modules/TestModule.sol";
import { ITREXFactory } from "contracts/factory/ITREXFactory.sol";
import { TREXFactory } from "contracts/factory/TREXFactory.sol";
import { ClaimTopicsRegistryProxy } from "contracts/proxy/ClaimTopicsRegistryProxy.sol";
import { IdentityRegistryProxy } from "contracts/proxy/IdentityRegistryProxy.sol";
import { IdentityRegistryStorageProxy } from "contracts/proxy/IdentityRegistryStorageProxy.sol";
import { ModularComplianceProxy } from "contracts/proxy/ModularComplianceProxy.sol";
import { TokenProxy } from "contracts/proxy/TokenProxy.sol";
import { TrustedIssuersRegistryProxy } from "contracts/proxy/TrustedIssuersRegistryProxy.sol";
import { ITREXImplementationAuthority } from "contracts/proxy/authority/ITREXImplementationAuthority.sol";
import { TREXImplementationAuthority } from "contracts/proxy/authority/TREXImplementationAuthority.sol";
import { ClaimTopicsRegistry } from "contracts/registry/implementation/ClaimTopicsRegistry.sol";
import { IdentityRegistry } from "contracts/registry/implementation/IdentityRegistry.sol";
import { IdentityRegistryStorage } from "contracts/registry/implementation/IdentityRegistryStorage.sol";
import { TrustedIssuersRegistry } from "contracts/registry/implementation/TrustedIssuersRegistry.sol";
import { Token } from "contracts/token/Token.sol";

/// @title TREXSuiteTest
/// @notice Base contract of the integration tests: before every test, deploys a complete T-REX v4 suite the way an
///  issuer runs it.
/// @dev What `setUp` deploys:
///  - ONCHAINID: an Identity implementation behind an ImplementationAuthority, an IdFactory that the TREXFactory may
///    use, a ClaimIssuer whose signing key holds the CLAIM purpose, and identities for Alice, Bob and Charlie;
///  - T-REX: the six implementations published as version 4.0.0 on a reference TREXImplementationAuthority, a
///    TREXFactory, and one token suite deployed by hand behind the T-REX proxies, with DefaultCompliance (a
///    compliance that allows every transfer) as its compliance.
///
///  State at the end of `setUp`:
///  - `deployer` owns every contract; `tokenAgent` is agent of the token and of the identity registry; the token is
///    agent of the identity registry too, because wallet recovery registers the new wallet through it;
///  - the claim topics registry requires CLAIM_TOPIC, and the trusted issuers registry trusts the ClaimIssuer for it;
///  - Alice and Bob are registered and hold a claim for CLAIM_TOPIC signed by the ClaimIssuer, so both are verified;
///    Charlie has an identity but is not registered;
///  - Alice holds ALICE_INITIAL_BALANCE tokens, Bob BOB_INITIAL_BALANCE, and the token is unpaused.
abstract contract TREXSuiteTest is Test {

    // ----- Constants -----

    /// @dev Key purposes and key type of ERC-734, the key manager of an ONCHAINID identity, as ONCHAINID numbers them.
    uint256 internal constant MANAGEMENT_KEY = 1;
    uint256 internal constant ACTION_KEY = 2;
    uint256 internal constant CLAIM_KEY = 3;
    uint256 internal constant ECDSA_KEY_TYPE = 1;

    /// @dev Signature scheme of ERC-735, the claim holder of an ONCHAINID identity, for a claim signed with ECDSA.
    uint256 internal constant ECDSA_CLAIM_SCHEME = 1;

    /// @dev The one claim topic the suite requires from investors, and the public data of the claims issued for it.
    uint256 internal constant CLAIM_TOPIC = uint256(keccak256("CLAIM_TOPIC"));
    bytes internal constant CLAIM_DATA = "Some claim public data.";

    /// @dev Investor countries are plain uint16 values for the registry; these two are arbitrary.
    uint16 internal constant ALICE_COUNTRY = 42;
    uint16 internal constant BOB_COUNTRY = 666;

    /// @dev Balances minted in `setUp`, in whole tokens: the suite's token has no decimals.
    uint256 internal constant ALICE_INITIAL_BALANCE = 1000;
    uint256 internal constant BOB_INITIAL_BALANCE = 500;

    string internal constant TOKEN_NAME = "TREXDINO";
    string internal constant TOKEN_SYMBOL = "TREX";
    uint8 internal constant TOKEN_DECIMALS = 0;

    /// @dev Decimals of the tokens the tests deploy through the TREXFactory with {_tokenDetails}.
    uint8 internal constant FACTORY_TOKEN_DECIMALS = 8;

    // ----- Accounts -----

    /// @dev Deploys and owns every contract of the suite, the TREXFactory and the implementation authority included.
    address internal deployer = makeAddr("deployer");
    /// @dev Manages the ONCHAINID identity of the token.
    address internal tokenIssuer = makeAddr("tokenIssuer");
    /// @dev Agent of the token and of the identity registry: mints, burns, freezes and registers investors.
    address internal tokenAgent = makeAddr("tokenAgent");
    /// @dev Manages the ClaimIssuer contract: adds its keys and revokes its claims.
    address internal claimIssuerManager = makeAddr("claimIssuerManager");
    /// @dev Investors. Alice and Bob are registered and eligible; Charlie has an identity but is not registered.
    address internal aliceWallet = makeAddr("aliceWallet");
    address internal bobWallet = makeAddr("bobWallet");
    address internal charlieWallet = makeAddr("charlieWallet");
    /// @dev A wallet with no role and no identity anywhere in the suite.
    address internal anotherWallet = makeAddr("anotherWallet");

    /// @dev The key that signs the ClaimIssuer's claims; it holds the CLAIM purpose on the ClaimIssuer.
    Account internal claimIssuerSigningKey = makeAccount("claimIssuerSigningKey");
    /// @dev A key with the ACTION purpose on Alice's identity.
    Account internal aliceActionKey = makeAccount("aliceActionKey");

    // ----- ONCHAINID -----

    Identity internal identityImplementation;
    ImplementationAuthority internal identityImplementationAuthority;
    IdFactory internal identityFactory;

    ClaimIssuer internal claimIssuer;
    Identity internal aliceIdentity;
    Identity internal bobIdentity;
    Identity internal charlieIdentity;

    // ----- T-REX implementations, authority and factory -----

    ClaimTopicsRegistry internal claimTopicsRegistryImplementation;
    TrustedIssuersRegistry internal trustedIssuersRegistryImplementation;
    IdentityRegistryStorage internal identityRegistryStorageImplementation;
    IdentityRegistry internal identityRegistryImplementation;
    ModularCompliance internal modularComplianceImplementation;
    Token internal tokenImplementation;

    TREXImplementationAuthority internal trexImplementationAuthority;
    TREXFactory internal trexFactory;

    // ----- Token suite -----

    ClaimTopicsRegistry internal claimTopicsRegistry;
    TrustedIssuersRegistry internal trustedIssuersRegistry;
    IdentityRegistryStorage internal identityRegistryStorage;
    IdentityRegistry internal identityRegistry;
    DefaultCompliance internal defaultCompliance;
    /// @dev The ONCHAINID identity of the token.
    Identity internal tokenIdentity;
    Token internal token;

    function setUp() public virtual {
        vm.startPrank(deployer);
        _deployImplementations();
        _deployOnchainId();
        _deployAuthorityAndFactory();
        _deployTokenSuite();
        vm.stopPrank();

        _deployClaimIssuer();
        _deployInvestorIdentities();
        _registerInvestors();
        _issueInitialClaims();
        _mintInitialBalancesAndUnpause();
    }

    // ----- Setup steps -----

    /// @dev Deploys the T-REX implementations and the ONCHAINID Identity implementation, as `deployer`.
    function _deployImplementations() private {
        claimTopicsRegistryImplementation = new ClaimTopicsRegistry();
        trustedIssuersRegistryImplementation = new TrustedIssuersRegistry();
        identityRegistryStorageImplementation = new IdentityRegistryStorage();
        identityRegistryImplementation = new IdentityRegistry();
        modularComplianceImplementation = new ModularCompliance();
        tokenImplementation = new Token();
        identityImplementation = new Identity(deployer, true);
    }

    /// @dev Deploys the ONCHAINID implementation authority and identity factory, as `deployer`.
    function _deployOnchainId() private {
        identityImplementationAuthority = new ImplementationAuthority(address(identityImplementation));
        identityFactory = new IdFactory(address(identityImplementationAuthority));
    }

    /// @dev Publishes the implementations as version 4.0.0 on a reference authority and deploys the TREXFactory on
    ///  it, allowed to create token identities on the IdFactory. Runs as `deployer`.
    function _deployAuthorityAndFactory() private {
        trexImplementationAuthority = new TREXImplementationAuthority(true, address(0), address(0));
        trexImplementationAuthority.addAndUseTREXVersion(_suiteVersion(), _implementations());

        trexFactory = new TREXFactory(address(trexImplementationAuthority), address(identityFactory));
        identityFactory.addTokenFactory(address(trexFactory));
    }

    /// @dev Deploys the registries and the token behind T-REX proxies, binds the identity registry to its storage and
    ///  makes `tokenAgent` agent of the token. Runs as `deployer`, who therefore owns every contract of the suite.
    function _deployTokenSuite() private {
        address authority = address(trexImplementationAuthority);
        claimTopicsRegistry = ClaimTopicsRegistry(address(new ClaimTopicsRegistryProxy(authority)));
        trustedIssuersRegistry = TrustedIssuersRegistry(address(new TrustedIssuersRegistryProxy(authority)));
        identityRegistryStorage = IdentityRegistryStorage(address(new IdentityRegistryStorageProxy(authority)));
        defaultCompliance = new DefaultCompliance();
        identityRegistry = IdentityRegistry(
            address(
                new IdentityRegistryProxy(
                    authority,
                    address(trustedIssuersRegistry),
                    address(claimTopicsRegistry),
                    address(identityRegistryStorage)
                )
            )
        );

        tokenIdentity = _deployIdentity(tokenIssuer);
        token = Token(
            address(
                new TokenProxy(
                    authority,
                    address(identityRegistry),
                    address(defaultCompliance),
                    TOKEN_NAME,
                    TOKEN_SYMBOL,
                    TOKEN_DECIMALS,
                    address(tokenIdentity)
                )
            )
        );

        identityRegistryStorage.bindIdentityRegistry(address(identityRegistry));
        token.addAgent(tokenAgent);
        claimTopicsRegistry.addClaimTopic(CLAIM_TOPIC);
    }

    /// @dev Deploys the ClaimIssuer managed by `claimIssuerManager`, gives its signing key the CLAIM purpose and
    ///  trusts it for the required claim topic.
    function _deployClaimIssuer() private {
        vm.startPrank(claimIssuerManager);
        claimIssuer = new ClaimIssuer(claimIssuerManager);
        claimIssuer.addKey(_keyHash(claimIssuerSigningKey.addr), CLAIM_KEY, ECDSA_KEY_TYPE);
        vm.stopPrank();

        uint256[] memory claimTopics = new uint256[](1);
        claimTopics[0] = CLAIM_TOPIC;
        vm.prank(deployer);
        trustedIssuersRegistry.addTrustedIssuer(claimIssuer, claimTopics);
    }

    /// @dev Deploys the identities of Alice, Bob and Charlie, each managed by the investor's wallet, and gives Alice's
    ///  identity an action key.
    function _deployInvestorIdentities() private {
        vm.startPrank(deployer);
        aliceIdentity = _deployIdentity(aliceWallet);
        bobIdentity = _deployIdentity(bobWallet);
        charlieIdentity = _deployIdentity(charlieWallet);
        vm.stopPrank();

        vm.prank(aliceWallet);
        aliceIdentity.addKey(_keyHash(aliceActionKey.addr), ACTION_KEY, ECDSA_KEY_TYPE);
    }

    /// @dev Makes `tokenAgent` and the token agents of the identity registry, then registers Alice and Bob.
    function _registerInvestors() private {
        vm.startPrank(deployer);
        identityRegistry.addAgent(tokenAgent);
        identityRegistry.addAgent(address(token));
        vm.stopPrank();

        address[] memory wallets = new address[](2);
        wallets[0] = aliceWallet;
        wallets[1] = bobWallet;
        IIdentity[] memory identities = new IIdentity[](2);
        identities[0] = aliceIdentity;
        identities[1] = bobIdentity;
        uint16[] memory countries = new uint16[](2);
        countries[0] = ALICE_COUNTRY;
        countries[1] = BOB_COUNTRY;

        vm.prank(tokenAgent);
        identityRegistry.batchRegisterIdentity(wallets, identities, countries);
    }

    /// @dev Adds a claim for the required topic, signed by the ClaimIssuer, to the identities of Alice and Bob.
    function _issueInitialClaims() private {
        _addSignedClaim(aliceIdentity, aliceWallet);
        _addSignedClaim(bobIdentity, bobWallet);
    }

    /// @dev Mints the initial balances of Alice and Bob, then unpauses the token (a proxied token starts paused).
    function _mintInitialBalancesAndUnpause() private {
        vm.startPrank(tokenAgent);
        token.mint(aliceWallet, ALICE_INITIAL_BALANCE);
        token.mint(bobWallet, BOB_INITIAL_BALANCE);
        token.unpause();
        vm.stopPrank();
    }

    // ----- Helpers for the tests -----

    /// @dev Deploys an ONCHAINID identity proxy on the suite's identity implementation authority, managed by
    ///  `_managementKey`.
    function _deployIdentity(address _managementKey) internal returns (Identity identity) {
        identity = Identity(address(new IdentityProxy(address(identityImplementationAuthority), _managementKey)));
    }

    /// @dev Adds to `_identity`, as its manager `_manager`, a claim for CLAIM_TOPIC signed by the ClaimIssuer.
    function _addSignedClaim(Identity _identity, address _manager) internal {
        bytes memory signature = _signClaim(claimIssuerSigningKey, address(_identity), CLAIM_TOPIC, CLAIM_DATA);
        vm.prank(_manager);
        _identity.addClaim(CLAIM_TOPIC, ECDSA_CLAIM_SCHEME, address(claimIssuer), signature, CLAIM_DATA, "");
    }

    /// @dev Signs a claim the way ONCHAINID's ClaimIssuer verifies it: an Ethereum signed message of
    ///  keccak256(abi.encode(identity, topic, data)). The 65-byte signature is the ECDSA values r, s and v, in that
    ///  order, as OpenZeppelin's ECDSA.recover reads them.
    function _signClaim(Account memory _signer, address _identity, uint256 _topic, bytes memory _data)
        internal
        pure
        returns (bytes memory signature)
    {
        bytes32 claimHash = keccak256(abi.encode(_identity, _topic, _data));
        (uint8 recoveryId, bytes32 signatureR, bytes32 signatureS) =
            vm.sign(_signer.key, ECDSA.toEthSignedMessageHash(claimHash));
        signature = abi.encodePacked(signatureR, signatureS, recoveryId);
    }

    /// @dev ERC-734 key identifier of an address key.
    function _keyHash(address _key) internal pure returns (bytes32) {
        return keccak256(abi.encode(_key));
    }

    /// @dev A uint256 array of one element. Solidity has no literal for dynamic arrays, hence these three helpers.
    function _uintArray(uint256 _first) internal pure returns (uint256[] memory values) {
        values = new uint256[](1);
        values[0] = _first;
    }

    /// @dev A uint256 array of two elements.
    function _uintArray(uint256 _first, uint256 _second) internal pure returns (uint256[] memory values) {
        values = new uint256[](2);
        values[0] = _first;
        values[1] = _second;
    }

    /// @dev A uint256 array of three elements.
    function _uintArray(uint256 _first, uint256 _second, uint256 _third)
        internal
        pure
        returns (uint256[] memory values)
    {
        values = new uint256[](3);
        values[0] = _first;
        values[1] = _second;
        values[2] = _third;
    }

    /// @dev The implementations deployed in `setUp`, as the authority stores them.
    function _implementations() internal view returns (ITREXImplementationAuthority.TREXContracts memory) {
        return ITREXImplementationAuthority.TREXContracts({
            tokenImplementation: address(tokenImplementation),
            ctrImplementation: address(claimTopicsRegistryImplementation),
            irImplementation: address(identityRegistryImplementation),
            irsImplementation: address(identityRegistryStorageImplementation),
            tirImplementation: address(trustedIssuersRegistryImplementation),
            mcImplementation: address(modularComplianceImplementation)
        });
    }

    /// @dev The version the suite's implementations are published under in `setUp`: 4.0.0.
    function _suiteVersion() internal pure returns (ITREXImplementationAuthority.Version memory) {
        return _version(4, 0, 0);
    }

    /// @dev A version number in the struct the implementation authority uses.
    function _version(uint8 _major, uint8 _minor, uint8 _patch)
        internal
        pure
        returns (ITREXImplementationAuthority.Version memory)
    {
        return ITREXImplementationAuthority.Version({ major: _major, minor: _minor, patch: _patch });
    }

    /// @dev Token details for a factory deployment owned by `_owner`, with FACTORY_TOKEN_DECIMALS decimals, a new
    ///  identity registry storage, a new token ONCHAINID, and no agent, module or module setting.
    function _tokenDetails(address _owner, string memory _name, string memory _symbol)
        internal
        pure
        returns (ITREXFactory.TokenDetails memory)
    {
        return ITREXFactory.TokenDetails({
            owner: _owner,
            name: _name,
            symbol: _symbol,
            decimals: FACTORY_TOKEN_DECIMALS,
            irs: address(0),
            ONCHAINID: address(0),
            irAgents: new address[](0),
            tokenAgents: new address[](0),
            complianceModules: new address[](0),
            complianceSettings: new bytes[](0)
        });
    }

    /// @dev Claim details with no required topic and no trusted issuer.
    function _noClaims() internal pure returns (ITREXFactory.ClaimDetails memory) {
        return ITREXFactory.ClaimDetails({
            claimTopics: new uint256[](0), issuers: new address[](0), issuerClaims: new uint256[][](0)
        });
    }

    /// @dev A ModularCompliance behind a proxy of the suite's implementation authority, owned by `deployer` and not
    ///  bound to any token yet.
    function _deployModularComplianceProxy() internal returns (ModularCompliance compliance) {
        vm.prank(deployer);
        compliance = ModularCompliance(address(new ModularComplianceProxy(address(trexImplementationAuthority))));
    }

    /// @dev A ModularCompliance deployed without proxy and initialized, owned by `deployer`.
    function _deployModularCompliance() internal returns (ModularCompliance compliance) {
        vm.startPrank(deployer);
        compliance = new ModularCompliance();
        compliance.init();
        vm.stopPrank();
    }

    /// @dev Gives the token a new ModularCompliance whose only module, a TestModule, refuses every transfer and every
    ///  mint.
    function _bindBlockingCompliance() internal {
        ModularCompliance compliance = _deployModularComplianceProxy();
        TestModule module = _deployTestModule();

        vm.startPrank(deployer);
        compliance.addModule(address(module));
        token.setCompliance(address(compliance));
        compliance.callModuleFunction(abi.encodeCall(TestModule.blockModule, (true)), address(module));
        vm.stopPrank();
    }

    /// @dev A TestModule deployed without proxy, as the module tests use it.
    function _deployTestModule() internal returns (TestModule module) {
        vm.prank(deployer);
        module = new TestModule();
    }

}
