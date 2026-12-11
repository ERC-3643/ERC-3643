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

import { IdFactory } from "@onchain-id/solidity/contracts/factory/IdFactory.sol";

import { ModularCompliance } from "contracts/compliance/modular/ModularCompliance.sol";
import { TestModule } from "contracts/compliance/modular/modules/TestModule.sol";
import { ITREXFactory } from "contracts/factory/ITREXFactory.sol";
import { TREXImplementationAuthority } from "contracts/proxy/authority/TREXImplementationAuthority.sol";
import { IdentityRegistry } from "contracts/registry/implementation/IdentityRegistry.sol";
import { Token } from "contracts/token/Token.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title TREXFactoryTest
/// @notice Tests TREXFactory, which deploys a complete token suite (token, identity registry and its storage, claim
///  topics and trusted issuers registries, compliance) in one transaction.
/// @dev Starts from the suite of {TREXSuiteTest}: `deployer` owns the factory, which uses the suite's implementation
///  authority and identity factory. The factory deploys every contract with CREATE2 from a salt, so a salt can be
///  used only once. `_tokenDetails` and `_noClaims` give the smallest valid deployment.
contract TREXFactoryTest is TREXSuiteTest {

    string internal constant SALT = "salt";

    /// @dev The deployment limits of the factory.
    uint256 internal constant MAX_CLAIM_ISSUERS = 5;
    uint256 internal constant MAX_CLAIM_TOPICS = 5;
    uint256 internal constant MAX_AGENTS = 5;
    uint256 internal constant MAX_MODULE_ACTIONS = 30;

    /// @dev The claim topic the deployed suite requires in {_fullDetails}.
    uint256 internal constant DEMO_TOPIC = uint256(keccak256("DEMO_TOPIC"));

    /// @dev Copies of the events of ITREXFactory, IIdFactory and Ownable that the tests expect. Solidity 0.8.17 cannot
    ///  emit an event declared in another contract (`emit ITREXFactory.Event` needs 0.8.21), so `vm.expectEmit` is
    ///  given these.
    event TREXSuiteDeployed(
        address indexed _token, address _ir, address _irs, address _tir, address _ctr, address _mc, string indexed _salt
    );
    event Deployed(address indexed _addr);
    event TokenLinked(address indexed token, address indexed identity);
    event IdFactorySet(address _idFactory);
    event ImplementationAuthoritySet(address _implementationAuthority);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    /// @dev The module that {_fullDetails} adds to the new compliance.
    TestModule internal module;

    function setUp() public override {
        super.setUp();
        module = _deployTestModule();
    }

    // ----- deployTREXSuite -----

    /// @dev The new contracts' addresses come from CREATE2, so this test checks only which events are emitted;
    ///  the next test checks the contracts themselves.
    function test_deployTREXSuite_CreatesTheTokenIdentityAndEmitsTREXSuiteDeployed() public {
        (ITREXFactory.TokenDetails memory tokenDetails, ITREXFactory.ClaimDetails memory claimDetails) = _fullDetails();

        vm.expectEmit(false, false, false, false, address(identityFactory));
        emit Deployed(address(0));
        vm.expectEmit(false, false, false, false, address(identityFactory));
        emit TokenLinked(address(0), address(0));
        vm.expectEmit(false, false, false, false, address(trexFactory));
        emit TREXSuiteDeployed(address(0), address(0), address(0), address(0), address(0), address(0), "");
        vm.prank(deployer);
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_DeploysASuiteWiredAsRequested() public {
        (ITREXFactory.TokenDetails memory tokenDetails, ITREXFactory.ClaimDetails memory claimDetails) = _fullDetails();

        Token newToken = _deploySuite(tokenDetails, claimDetails);

        IdentityRegistry newRegistry = IdentityRegistry(address(newToken.identityRegistry()));
        ModularCompliance newCompliance = ModularCompliance(address(newToken.compliance()));
        assertEq(newToken.owner(), deployer, "owner of the token");
        assertTrue(newToken.onchainID() != address(0), "the token should have an identity");
        assertTrue(newToken.isAgent(bobWallet), "bob should be agent of the token");
        assertTrue(newRegistry.isAgent(aliceWallet), "alice should be agent of the identity registry");
        assertTrue(newRegistry.isAgent(address(newToken)), "the token should be agent of the identity registry");
        assertEq(newRegistry.topicsRegistry().getClaimTopics(), _uintArray(DEMO_TOPIC), "required claim topics");
        assertTrue(newRegistry.issuersRegistry().isTrustedIssuer(address(claimIssuer)), "trusted claim issuer");
        assertTrue(newCompliance.isModuleBound(address(module)), "the module should be bound to the compliance");
    }

    function test_deployTREXSuite_RevertWhen_SenderIsNotTheOwner() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_RevertWhen_SaltWasAlreadyUsed() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        vm.startPrank(deployer);
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);

        vm.expectRevert(bytes("token already deployed"));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
        vm.stopPrank();
    }

    /// @dev Each trusted issuer needs its own list of topics: one issuer with no list is refused.
    function test_deployTREXSuite_RevertWhen_IssuersAndTheirTopicListsDoNotMatch() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        claimDetails.issuers = new address[](1);

        vm.prank(deployer);
        vm.expectRevert(bytes("claim pattern not valid"));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_RevertWhen_MoreThanFiveClaimIssuers() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        claimDetails.issuers = new address[](MAX_CLAIM_ISSUERS + 1);
        claimDetails.issuerClaims = new uint256[][](MAX_CLAIM_ISSUERS + 1);

        vm.prank(deployer);
        vm.expectRevert(bytes("max 5 claim issuers at deployment"));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_RevertWhen_MoreThanFiveClaimTopics() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        claimDetails.claimTopics = new uint256[](MAX_CLAIM_TOPICS + 1);

        vm.prank(deployer);
        vm.expectRevert(bytes("max 5 claim topics at deployment"));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_RevertWhen_MoreThanFiveAgents() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        tokenDetails.irAgents = new address[](MAX_AGENTS + 1);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(deployer);
        vm.expectRevert(bytes("max 5 agents at deployment"));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_RevertWhen_MoreThanThirtyComplianceModules() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        tokenDetails.complianceModules = new address[](MAX_MODULE_ACTIONS + 1);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(deployer);
        vm.expectRevert(bytes("max 30 module actions at deployment"));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    /// @dev Each setting is a call to the module at the same index, so there cannot be more settings than modules.
    function test_deployTREXSuite_RevertWhen_ComplianceSettingsOutnumberModules() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        tokenDetails.complianceSettings = new bytes[](1);
        tokenDetails.complianceSettings[0] = hex"00";
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(deployer);
        vm.expectRevert(bytes("invalid compliance pattern"));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    /// @dev When a contract of the suite reverts in its constructor (here the token proxy, which refuses 19
    ///  decimals), CREATE2 returns no contract and the factory reverts without data.
    function test_deployTREXSuite_RevertWhen_AContractOfTheSuiteFailsToDeploy() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        tokenDetails.decimals = 19;
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(deployer);
        vm.expectRevert(bytes(""));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    // ----- getToken -----

    function test_getToken_ReturnsTheTokenDeployedWithTheSalt() public {
        assertEq(trexFactory.getToken(SALT), address(0), "no token before the deployment");

        vm.prank(deployer);
        trexFactory.deployTREXSuite(SALT, _defaultTokenDetails(deployer), _noClaims());

        Token newToken = Token(trexFactory.getToken(SALT));
        assertEq(newToken.name(), "Token name", "name of the token deployed with the salt");
    }

    // ----- setImplementationAuthority -----

    function test_setImplementationAuthority_SetsTheAuthority() public {
        vm.startPrank(deployer);
        TREXImplementationAuthority newAuthority = new TREXImplementationAuthority(true, address(0), address(0));
        newAuthority.addAndUseTREXVersion(_suiteVersion(), _implementations());

        vm.expectEmit(address(trexFactory));
        emit ImplementationAuthoritySet(address(newAuthority));
        trexFactory.setImplementationAuthority(address(newAuthority));
        vm.stopPrank();

        assertEq(trexFactory.getImplementationAuthority(), address(newAuthority), "implementation authority");
    }

    function test_setImplementationAuthority_RevertWhen_AuthorityIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        trexFactory.setImplementationAuthority(address(0));
    }

    /// @dev An authority with no version in use has no implementation to give the factory's proxies.
    function test_setImplementationAuthority_RevertWhen_AuthorityHasNoImplementations() public {
        TREXImplementationAuthority emptyAuthority = new TREXImplementationAuthority(true, address(0), address(0));

        vm.prank(deployer);
        vm.expectRevert(bytes("invalid Implementation Authority"));
        trexFactory.setImplementationAuthority(address(emptyAuthority));
    }

    // ----- setIdFactory -----

    function test_setIdFactory_SetsTheIdFactory() public {
        vm.startPrank(deployer);
        IdFactory newIdFactory = new IdFactory(address(identityImplementationAuthority));

        vm.expectEmit(address(trexFactory));
        emit IdFactorySet(address(newIdFactory));
        trexFactory.setIdFactory(address(newIdFactory));
        vm.stopPrank();

        assertEq(trexFactory.getIdFactory(), address(newIdFactory), "identity factory");
    }

    function test_setIdFactory_RevertWhen_IdFactoryIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        trexFactory.setIdFactory(address(0));
    }

    // ----- recoverContractOwnership -----

    /// @dev A suite deployed with the factory as its owner stays with the factory until the factory's owner takes it
    ///  back for someone.
    function test_recoverContractOwnership_TransfersOwnership_WhenTheFactoryOwnsTheContract() public {
        Token newToken = _deploySuite(_defaultTokenDetails(address(trexFactory)), _noClaims());

        vm.expectEmit(address(newToken));
        emit OwnershipTransferred(address(trexFactory), aliceWallet);
        vm.prank(deployer);
        trexFactory.recoverContractOwnership(address(newToken), aliceWallet);

        assertEq(newToken.owner(), aliceWallet, "owner of the token");
    }

    function test_recoverContractOwnership_RevertWhen_SenderIsNotTheOwner() public {
        Token newToken = _deploySuite(_defaultTokenDetails(deployer), _noClaims());

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trexFactory.recoverContractOwnership(address(newToken), aliceWallet);
    }

    // ----- Helpers -----

    /// @dev The smallest valid token details: owned by `_owner`, no agent, no module.
    function _defaultTokenDetails(address _owner) private pure returns (ITREXFactory.TokenDetails memory) {
        return _tokenDetails(_owner, "Token name", "SYM");
    }

    /// @dev A deployment that uses every option: Alice as agent of the identity registry, Bob as agent of the token,
    ///  `module` with one setting call, DEMO_TOPIC required, and the suite's ClaimIssuer trusted for it.
    function _fullDetails()
        private
        view
        returns (ITREXFactory.TokenDetails memory tokenDetails, ITREXFactory.ClaimDetails memory claimDetails)
    {
        tokenDetails = _defaultTokenDetails(deployer);
        tokenDetails.irAgents = new address[](1);
        tokenDetails.irAgents[0] = aliceWallet;
        tokenDetails.tokenAgents = new address[](1);
        tokenDetails.tokenAgents[0] = bobWallet;
        tokenDetails.complianceModules = new address[](1);
        tokenDetails.complianceModules[0] = address(module);
        tokenDetails.complianceSettings = new bytes[](1);
        tokenDetails.complianceSettings[0] = abi.encodeCall(TestModule.doSomething, (42));

        claimDetails = _noClaims();
        claimDetails.claimTopics = _uintArray(DEMO_TOPIC);
        claimDetails.issuers = new address[](1);
        claimDetails.issuers[0] = address(claimIssuer);
        claimDetails.issuerClaims = new uint256[][](1);
        claimDetails.issuerClaims[0] = _uintArray(DEMO_TOPIC);
    }

    /// @dev Deploys a suite with SALT, as `deployer`, and returns its token.
    function _deploySuite(ITREXFactory.TokenDetails memory _details, ITREXFactory.ClaimDetails memory _claims)
        private
        returns (Token newToken)
    {
        vm.prank(deployer);
        trexFactory.deployTREXSuite(SALT, _details, _claims);
        newToken = Token(trexFactory.getToken(SALT));
    }

}
