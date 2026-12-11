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

import { IClaimIssuer } from "@onchain-id/solidity/contracts/interface/IClaimIssuer.sol";
import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";

import { ClaimIssuerTrick } from "contracts/_testContracts/ClaimIssuerTrick.sol";
import { IdentityRegistry } from "contracts/registry/implementation/IdentityRegistry.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

contract IdentityRegistryTest is TREXSuiteTest {

    /// @dev Mirror IIdentityRegistry: solc 0.8.17 cannot emit an event through its interface name.
    event ClaimTopicsRegistrySet(address indexed claimTopicsRegistry);
    event IdentityStorageSet(address indexed identityStorage);
    event TrustedIssuersRegistrySet(address indexed trustedIssuersRegistry);
    event IdentityUpdated(IIdentity indexed oldIdentity, IIdentity indexed newIdentity);
    event CountryUpdated(address indexed investorAddress, uint16 indexed country);

    // ----- init -----

    function test_init_RevertWhen_AlreadyInitialized() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("Initializable: contract is already initialized"));
        identityRegistry.init(address(0), address(0), address(0));
    }

    function test_init_RevertWhen_TrustedIssuersRegistryIsTheZeroAddress() public {
        IdentityRegistry freshRegistry = new IdentityRegistry();
        address registry = makeAddr("registry");

        vm.expectRevert(bytes("invalid argument - zero address"));
        freshRegistry.init(address(0), registry, registry);
    }

    function test_init_RevertWhen_ClaimTopicsRegistryIsTheZeroAddress() public {
        IdentityRegistry freshRegistry = new IdentityRegistry();
        address registry = makeAddr("registry");

        vm.expectRevert(bytes("invalid argument - zero address"));
        freshRegistry.init(registry, address(0), registry);
    }

    function test_init_RevertWhen_IdentityStorageIsTheZeroAddress() public {
        IdentityRegistry freshRegistry = new IdentityRegistry();
        address registry = makeAddr("registry");

        vm.expectRevert(bytes("invalid argument - zero address"));
        freshRegistry.init(registry, registry, address(0));
    }

    // ----- updateIdentity -----

    function test_updateIdentity_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        identityRegistry.updateIdentity(address(bobIdentity), charlieIdentity);
    }

    function test_updateIdentity_ReplacesTheIdentityOfTheWallet() public {
        vm.expectEmit(address(identityRegistry));
        emit IdentityUpdated(aliceIdentity, charlieIdentity);
        vm.prank(tokenAgent);
        identityRegistry.updateIdentity(aliceWallet, charlieIdentity);

        assertEq(address(identityRegistry.identity(aliceWallet)), address(charlieIdentity), "identity of alice");
    }

    // ----- updateCountry -----

    function test_updateCountry_ReplacesTheCountryOfTheWallet() public {
        vm.expectEmit(address(identityRegistry));
        emit CountryUpdated(aliceWallet, 250);
        vm.prank(tokenAgent);
        identityRegistry.updateCountry(aliceWallet, 250);

        assertEq(identityRegistry.investorCountry(aliceWallet), 250, "country of alice");
    }

    function test_updateCountry_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        identityRegistry.updateCountry(address(bobIdentity), 100);
    }

    // ----- deleteIdentity -----

    function test_deleteIdentity_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        identityRegistry.deleteIdentity(bobWallet);
    }

    // ----- contains / identity -----

    function test_contains_ReturnsWhetherTheWalletIsRegistered() public view {
        assertTrue(identityRegistry.contains(aliceWallet), "alice is registered");
        assertFalse(identityRegistry.contains(charlieWallet), "charlie is not registered");
    }

    function test_identity_ReturnsTheIdentityOfTheWallet() public view {
        assertEq(address(identityRegistry.identity(aliceWallet)), address(aliceIdentity), "identity of alice");
        assertEq(address(identityRegistry.identity(charlieWallet)), address(0), "charlie has none");
    }

    // ----- registerIdentity -----

    function test_registerIdentity_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        identityRegistry.registerIdentity(address(0), IIdentity(address(0)), 0);
    }

    // ----- setIdentityRegistryStorage -----

    function test_setIdentityRegistryStorage_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        identityRegistry.setIdentityRegistryStorage(address(0));
    }

    function test_setIdentityRegistryStorage_SetsTheStorage() public {
        vm.expectEmit(address(identityRegistry));
        emit IdentityStorageSet(address(0));
        vm.prank(deployer);
        identityRegistry.setIdentityRegistryStorage(address(0));

        assertEq(address(identityRegistry.identityStorage()), address(0), "identity storage");
    }

    // ----- setClaimTopicsRegistry -----

    function test_setClaimTopicsRegistry_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        identityRegistry.setClaimTopicsRegistry(address(0));
    }

    function test_setClaimTopicsRegistry_SetsTheRegistry() public {
        vm.expectEmit(address(identityRegistry));
        emit ClaimTopicsRegistrySet(address(0));
        vm.prank(deployer);
        identityRegistry.setClaimTopicsRegistry(address(0));

        assertEq(address(identityRegistry.topicsRegistry()), address(0), "claim topics registry");
    }

    // ----- setTrustedIssuersRegistry -----

    function test_setTrustedIssuersRegistry_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        identityRegistry.setTrustedIssuersRegistry(address(0));
    }

    function test_setTrustedIssuersRegistry_SetsTheRegistry() public {
        vm.expectEmit(address(identityRegistry));
        emit TrustedIssuersRegistrySet(address(0));
        vm.prank(deployer);
        identityRegistry.setTrustedIssuersRegistry(address(0));

        assertEq(address(identityRegistry.issuersRegistry()), address(0), "trusted issuers registry");
    }

    // ----- isVerified -----

    function test_isVerified_ReturnsTrue_WhenRegisteredAndNoClaimTopicIsRequired() public {
        vm.prank(tokenAgent);
        identityRegistry.registerIdentity(charlieWallet, charlieIdentity, 0);

        assertFalse(identityRegistry.isVerified(charlieWallet), "charlie holds no claim for the required topic");

        uint256[] memory topics = claimTopicsRegistry.getClaimTopics();
        vm.startPrank(deployer);
        for (uint256 i = 0; i < topics.length; ++i) {
            claimTopicsRegistry.removeClaimTopic(topics[i]);
        }
        vm.stopPrank();

        assertTrue(identityRegistry.isVerified(charlieWallet), "no topic is required any more");
    }

    /// @dev Every required topic is checked in turn: a valid claim for the first topic is not enough.
    function test_isVerified_RequiresAClaimForEachRequiredTopic() public {
        uint256 secondTopic = uint256(keccak256("SECOND_CLAIM_TOPIC"));
        vm.startPrank(deployer);
        claimTopicsRegistry.addClaimTopic(secondTopic);
        trustedIssuersRegistry.updateIssuerClaimTopics(claimIssuerContract, _uintArray(CLAIM_TOPIC, secondTopic));
        vm.stopPrank();

        assertFalse(identityRegistry.isVerified(aliceWallet), "alice holds no claim for the second topic");

        bytes memory data = "second claim";
        bytes memory signature = _signClaim(claimIssuerSigningKey, address(aliceIdentity), secondTopic, data);
        vm.prank(aliceWallet);
        aliceIdentity.addClaim(secondTopic, ECDSA_CLAIM_SCHEME, address(claimIssuerContract), signature, data, "");

        assertTrue(identityRegistry.isVerified(aliceWallet), "alice holds a claim for both topics");
    }

    function test_isVerified_ReturnsFalse_WhenNoIssuerIsTrustedForARequiredTopic() public {
        assertTrue(identityRegistry.isVerified(aliceWallet), "alice is verified at setup");

        uint256[] memory topics = claimTopicsRegistry.getClaimTopics();
        IClaimIssuer[] memory issuers = trustedIssuersRegistry.getTrustedIssuersForClaimTopic(topics[0]);
        vm.startPrank(deployer);
        for (uint256 i = 0; i < issuers.length; ++i) {
            trustedIssuersRegistry.removeTrustedIssuer(issuers[i]);
        }
        vm.stopPrank();

        assertFalse(identityRegistry.isVerified(aliceWallet), "no issuer is trusted for the required topic");
    }

    function test_isVerified_ReturnsFalse_WhenTheOnlyRequiredClaimIsRevoked() public {
        assertTrue(identityRegistry.isVerified(aliceWallet), "alice is verified at setup");

        uint256[] memory topics = claimTopicsRegistry.getClaimTopics();
        bytes32[] memory claimIds = aliceIdentity.getClaimIdsByTopic(topics[0]);
        (,,, bytes memory signature,,) = aliceIdentity.getClaim(claimIds[0]);

        vm.prank(claimIssuer);
        claimIssuerContract.revokeClaimBySignature(signature);

        assertFalse(identityRegistry.isVerified(aliceWallet), "the only claim is revoked");
    }

    function test_isVerified_ReturnsTrue_WhenAnIssuerRevertsButAnotherClaimIsValid() public {
        ClaimIssuerTrick trickyClaimIssuer = new ClaimIssuerTrick();
        uint256[] memory claimTopics = claimTopicsRegistry.getClaimTopics();

        vm.startPrank(deployer);
        trustedIssuersRegistry.removeTrustedIssuer(claimIssuerContract);
        trustedIssuersRegistry.addTrustedIssuer(IClaimIssuer(address(trickyClaimIssuer)), claimTopics);
        trustedIssuersRegistry.addTrustedIssuer(claimIssuerContract, claimTopics);
        vm.stopPrank();

        bytes32[] memory claimIds = aliceIdentity.getClaimIdsByTopic(claimTopics[0]);
        (uint256 topic, uint256 scheme, address issuer, bytes memory signature, bytes memory data, string memory uri) =
            aliceIdentity.getClaim(claimIds[0]);

        vm.startPrank(aliceWallet);
        aliceIdentity.removeClaim(claimIds[0]);
        aliceIdentity.addClaim(claimTopics[0], ECDSA_CLAIM_SCHEME, address(trickyClaimIssuer), hex"00", hex"00", "");
        aliceIdentity.addClaim(topic, scheme, issuer, signature, data, uri);
        vm.stopPrank();

        assertTrue(identityRegistry.isVerified(aliceWallet), "the claim of the honest issuer is still valid");
    }

    function test_isVerified_ReturnsFalse_WhenAnIssuerRevertsAndNoOtherClaimIsValid() public {
        ClaimIssuerTrick trickyClaimIssuer = new ClaimIssuerTrick();
        uint256[] memory claimTopics = claimTopicsRegistry.getClaimTopics();

        vm.prank(deployer);
        trustedIssuersRegistry.addTrustedIssuer(IClaimIssuer(address(trickyClaimIssuer)), claimTopics);

        bytes32[] memory claimIds = aliceIdentity.getClaimIdsByTopic(claimTopics[0]);
        vm.startPrank(aliceWallet);
        aliceIdentity.removeClaim(claimIds[0]);
        aliceIdentity.addClaim(claimTopics[0], ECDSA_CLAIM_SCHEME, address(trickyClaimIssuer), hex"00", hex"00", "");
        vm.stopPrank();

        assertFalse(identityRegistry.isVerified(aliceWallet), "the only claim left comes from the reverting issuer");
    }

}
