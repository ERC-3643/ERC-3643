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

import { Identity } from "@onchain-id/solidity/contracts/Identity.sol";
import { IClaimIssuer } from "@onchain-id/solidity/contracts/interface/IClaimIssuer.sol";
import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";

import { ClaimIssuerTrick } from "contracts/_testContracts/ClaimIssuerTrick.sol";
import { IdentityRegistry } from "contracts/registry/implementation/IdentityRegistry.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title IdentityRegistryTest
/// @notice Tests the identity registry: who may register, update and delete investors, which registries it reads,
///  and when `isVerified` considers a wallet eligible.
/// @dev Starts from the suite of {TREXSuiteTest}: `deployer` owns the registry and `tokenAgent` is one of its agents.
///  Alice and Bob are registered and verified; Charlie has an identity but is not registered. A wallet is verified when
///  it is registered and its identity holds, for every required claim topic, a valid claim from an issuer trusted for
///  that topic.
contract IdentityRegistryTest is TREXSuiteTest {

    /// @dev The country the tests register or write; the value itself is arbitrary.
    uint16 internal constant NEW_COUNTRY = 250;

    /// @dev Copies of the events of IIdentityRegistry that the tests expect. Solidity 0.8.17 cannot emit an event
    ///  declared in another contract (`emit IIdentityRegistry.Event` needs 0.8.21), so `vm.expectEmit` is given these.
    event ClaimTopicsRegistrySet(address indexed claimTopicsRegistry);
    event IdentityStorageSet(address indexed identityStorage);
    event TrustedIssuersRegistrySet(address indexed trustedIssuersRegistry);
    event IdentityRegistered(address indexed investorAddress, IIdentity indexed identity);
    event IdentityRemoved(address indexed investorAddress, IIdentity indexed identity);
    event IdentityUpdated(IIdentity indexed oldIdentity, IIdentity indexed newIdentity);
    event CountryUpdated(address indexed investorAddress, uint16 indexed country);

    // ----- init -----

    function test_init_RevertWhen_AlreadyInitialized() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("Initializable: contract is already initialized"));
        identityRegistry.init(address(0), address(0), address(0));
    }

    /// @dev The three `init` tests below run on a registry deployed without proxy and not initialized yet. `registry`
    ///  stands for any non-zero registry address.
    function test_init_RevertWhen_TrustedIssuersRegistryIsTheZeroAddress() public {
        IdentityRegistry uninitializedRegistry = new IdentityRegistry();
        address registry = makeAddr("registry");

        vm.expectRevert(bytes("invalid argument - zero address"));
        uninitializedRegistry.init(address(0), registry, registry);
    }

    function test_init_RevertWhen_ClaimTopicsRegistryIsTheZeroAddress() public {
        IdentityRegistry uninitializedRegistry = new IdentityRegistry();
        address registry = makeAddr("registry");

        vm.expectRevert(bytes("invalid argument - zero address"));
        uninitializedRegistry.init(registry, address(0), registry);
    }

    function test_init_RevertWhen_IdentityStorageIsTheZeroAddress() public {
        IdentityRegistry uninitializedRegistry = new IdentityRegistry();
        address registry = makeAddr("registry");

        vm.expectRevert(bytes("invalid argument - zero address"));
        uninitializedRegistry.init(registry, registry, address(0));
    }

    // ----- registerIdentity -----

    function test_registerIdentity_RegistersTheWallet() public {
        vm.expectEmit(address(identityRegistry));
        emit IdentityRegistered(charlieWallet, charlieIdentity);
        vm.prank(tokenAgent);
        identityRegistry.registerIdentity(charlieWallet, charlieIdentity, NEW_COUNTRY);

        assertTrue(identityRegistry.contains(charlieWallet), "charlie should be registered");
        assertEq(address(identityRegistry.identity(charlieWallet)), address(charlieIdentity), "identity of charlie");
        assertEq(identityRegistry.investorCountry(charlieWallet), NEW_COUNTRY, "country of charlie");
    }

    function test_registerIdentity_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        identityRegistry.registerIdentity(charlieWallet, charlieIdentity, NEW_COUNTRY);
    }

    // ----- updateIdentity -----

    function test_updateIdentity_ReplacesTheIdentityOfTheWallet() public {
        vm.expectEmit(address(identityRegistry));
        emit IdentityUpdated(aliceIdentity, charlieIdentity);
        vm.prank(tokenAgent);
        identityRegistry.updateIdentity(aliceWallet, charlieIdentity);

        assertEq(address(identityRegistry.identity(aliceWallet)), address(charlieIdentity), "identity of alice");
    }

    function test_updateIdentity_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        identityRegistry.updateIdentity(bobWallet, charlieIdentity);
    }

    // ----- updateCountry -----

    function test_updateCountry_ReplacesTheCountryOfTheWallet() public {
        vm.expectEmit(address(identityRegistry));
        emit CountryUpdated(aliceWallet, NEW_COUNTRY);
        vm.prank(tokenAgent);
        identityRegistry.updateCountry(aliceWallet, NEW_COUNTRY);

        assertEq(identityRegistry.investorCountry(aliceWallet), NEW_COUNTRY, "country of alice");
    }

    function test_updateCountry_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        identityRegistry.updateCountry(bobWallet, NEW_COUNTRY);
    }

    // ----- deleteIdentity -----

    function test_deleteIdentity_UnregistersTheWallet() public {
        vm.expectEmit(address(identityRegistry));
        emit IdentityRemoved(bobWallet, bobIdentity);
        vm.prank(tokenAgent);
        identityRegistry.deleteIdentity(bobWallet);

        assertFalse(identityRegistry.contains(bobWallet), "bob should no longer be registered");
        assertFalse(identityRegistry.isVerified(bobWallet), "bob should no longer be verified");
    }

    function test_deleteIdentity_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        identityRegistry.deleteIdentity(bobWallet);
    }

    // ----- contains -----

    function test_contains_ReturnsWhetherTheWalletIsRegistered() public view {
        assertTrue(identityRegistry.contains(aliceWallet), "alice is registered");
        assertFalse(identityRegistry.contains(charlieWallet), "charlie is not registered");
    }

    // ----- identity -----

    function test_identity_ReturnsTheIdentityOfTheWallet() public view {
        assertEq(address(identityRegistry.identity(aliceWallet)), address(aliceIdentity), "identity of alice");
        assertEq(address(identityRegistry.identity(charlieWallet)), address(0), "charlie has none");
    }

    // ----- setIdentityRegistryStorage -----

    function test_setIdentityRegistryStorage_SetsTheStorage() public {
        address newStorage = makeAddr("newIdentityRegistryStorage");

        vm.expectEmit(address(identityRegistry));
        emit IdentityStorageSet(newStorage);
        vm.prank(deployer);
        identityRegistry.setIdentityRegistryStorage(newStorage);

        assertEq(address(identityRegistry.identityStorage()), newStorage, "identity storage");
    }

    function test_setIdentityRegistryStorage_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        identityRegistry.setIdentityRegistryStorage(anotherWallet);
    }

    // ----- setClaimTopicsRegistry -----

    function test_setClaimTopicsRegistry_SetsTheRegistry() public {
        address newRegistry = makeAddr("newClaimTopicsRegistry");

        vm.expectEmit(address(identityRegistry));
        emit ClaimTopicsRegistrySet(newRegistry);
        vm.prank(deployer);
        identityRegistry.setClaimTopicsRegistry(newRegistry);

        assertEq(address(identityRegistry.topicsRegistry()), newRegistry, "claim topics registry");
    }

    function test_setClaimTopicsRegistry_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        identityRegistry.setClaimTopicsRegistry(anotherWallet);
    }

    // ----- setTrustedIssuersRegistry -----

    function test_setTrustedIssuersRegistry_SetsTheRegistry() public {
        address newRegistry = makeAddr("newTrustedIssuersRegistry");

        vm.expectEmit(address(identityRegistry));
        emit TrustedIssuersRegistrySet(newRegistry);
        vm.prank(deployer);
        identityRegistry.setTrustedIssuersRegistry(newRegistry);

        assertEq(address(identityRegistry.issuersRegistry()), newRegistry, "trusted issuers registry");
    }

    function test_setTrustedIssuersRegistry_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        identityRegistry.setTrustedIssuersRegistry(anotherWallet);
    }

    // ----- isVerified -----

    function test_isVerified_ReturnsFalse_ForAWalletThatIsNotRegistered() public view {
        assertFalse(identityRegistry.isVerified(charlieWallet), "charlie is not registered");
    }

    function test_isVerified_ReturnsTrue_WhenRegisteredAndNoClaimTopicIsRequired() public {
        vm.prank(tokenAgent);
        identityRegistry.registerIdentity(charlieWallet, charlieIdentity, NEW_COUNTRY);
        assertFalse(identityRegistry.isVerified(charlieWallet), "charlie holds no claim for CLAIM_TOPIC");

        vm.prank(deployer);
        claimTopicsRegistry.removeClaimTopic(CLAIM_TOPIC);

        assertTrue(identityRegistry.isVerified(charlieWallet), "no topic is required any more");
    }

    /// @dev Every required topic is checked in turn: a valid claim for the first topic is not enough.
    function test_isVerified_RequiresAClaimForEachRequiredTopic() public {
        uint256 secondTopic = uint256(keccak256("SECOND_CLAIM_TOPIC"));
        vm.startPrank(deployer);
        claimTopicsRegistry.addClaimTopic(secondTopic);
        trustedIssuersRegistry.updateIssuerClaimTopics(claimIssuer, _uintArray(CLAIM_TOPIC, secondTopic));
        vm.stopPrank();

        assertFalse(identityRegistry.isVerified(aliceWallet), "alice holds no claim for the second topic");

        bytes memory data = "second claim";
        bytes memory signature = _signClaim(claimIssuerSigningKey, address(aliceIdentity), secondTopic, data);
        vm.prank(aliceWallet);
        aliceIdentity.addClaim(secondTopic, ECDSA_CLAIM_SCHEME, address(claimIssuer), signature, data, "");

        assertTrue(identityRegistry.isVerified(aliceWallet), "alice holds a claim for both topics");
    }

    function test_isVerified_ReturnsFalse_WhenNoIssuerIsTrustedForARequiredTopic() public {
        vm.prank(deployer);
        trustedIssuersRegistry.removeTrustedIssuer(claimIssuer);

        assertFalse(identityRegistry.isVerified(aliceWallet), "no issuer is trusted for CLAIM_TOPIC");
    }

    function test_isVerified_ReturnsFalse_WhenTheOnlyRequiredClaimIsRevoked() public {
        bytes32[] memory claimIds = aliceIdentity.getClaimIdsByTopic(CLAIM_TOPIC);
        (,,, bytes memory signature,,) = aliceIdentity.getClaim(claimIds[0]);

        vm.prank(claimIssuerManager);
        claimIssuer.revokeClaimBySignature(signature);

        assertFalse(identityRegistry.isVerified(aliceWallet), "alice's only claim is revoked");
    }

    /// @dev A trusted issuer that reverts when asked about a claim must not block the other trusted issuers. The
    ///  reverting issuer is trusted first, so `isVerified` asks it first, then moves on to the suite's issuer.
    function test_isVerified_ReturnsTrue_WhenAnIssuerRevertsButAnotherClaimIsValid() public {
        address revertingIssuer = _deployRevertingIssuer();
        vm.startPrank(deployer);
        trustedIssuersRegistry.removeTrustedIssuer(claimIssuer);
        trustedIssuersRegistry.addTrustedIssuer(IClaimIssuer(revertingIssuer), _uintArray(CLAIM_TOPIC));
        trustedIssuersRegistry.addTrustedIssuer(claimIssuer, _uintArray(CLAIM_TOPIC));
        vm.stopPrank();

        _addClaimFrom(revertingIssuer, aliceIdentity, aliceWallet);

        assertTrue(identityRegistry.isVerified(aliceWallet), "alice's claim from the suite's issuer is still valid");
    }

    function test_isVerified_ReturnsFalse_WhenAnIssuerRevertsAndNoOtherClaimIsValid() public {
        address revertingIssuer = _deployRevertingIssuer();
        vm.prank(deployer);
        trustedIssuersRegistry.addTrustedIssuer(IClaimIssuer(revertingIssuer), _uintArray(CLAIM_TOPIC));

        // Replace Alice's valid claim with one from the reverting issuer.
        bytes32 validClaimId = aliceIdentity.getClaimIdsByTopic(CLAIM_TOPIC)[0];
        vm.prank(aliceWallet);
        aliceIdentity.removeClaim(validClaimId);
        _addClaimFrom(revertingIssuer, aliceIdentity, aliceWallet);

        assertFalse(identityRegistry.isVerified(aliceWallet), "alice's only claim comes from the reverting issuer");
    }

    // ----- Helpers -----

    /// @dev A ClaimIssuerTrick: it answers `true` when an identity asks about its own claim, which lets the claim be
    ///  added, and reverts when anyone else asks, as the identity registry does.
    function _deployRevertingIssuer() private returns (address revertingIssuer) {
        revertingIssuer = address(new ClaimIssuerTrick());
    }

    /// @dev Adds to `_identity`, as its manager `_manager`, a claim for CLAIM_TOPIC from `_issuer`, with an empty
    ///  signature and data.
    function _addClaimFrom(address _issuer, Identity _identity, address _manager) private {
        vm.prank(_manager);
        _identity.addClaim(CLAIM_TOPIC, ECDSA_CLAIM_SCHEME, _issuer, hex"00", hex"00", "");
    }

}
