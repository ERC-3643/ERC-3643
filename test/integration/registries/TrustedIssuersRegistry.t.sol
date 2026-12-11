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

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title TrustedIssuersRegistryTest
/// @notice Tests the list of claim issuers the token trusts, and the claim topics each one is trusted for.
/// @dev Starts from the suite of {TREXSuiteTest}: `deployer` owns the registry, which trusts the suite's ClaimIssuer
///  for CLAIM_TOPIC. The registry stores issuer addresses without calling them, so the issuers the tests add are plain
///  addresses. Topic numbers other than CLAIM_TOPIC are arbitrary.
contract TrustedIssuersRegistryTest is TREXSuiteTest {

    /// @dev The registry trusts an issuer for at most 15 topics, and trusts at most 50 issuers.
    uint256 internal constant MAX_TOPICS_PER_ISSUER = 15;
    uint256 internal constant MAX_TRUSTED_ISSUERS = 50;

    /// @dev Copies of the events of ITrustedIssuersRegistry that the tests expect. Solidity 0.8.17 cannot emit an event
    ///  declared in another contract (`emit ITrustedIssuersRegistry.Event` needs 0.8.21), so `vm.expectEmit` is given
    ///  these.
    event TrustedIssuerAdded(IClaimIssuer indexed trustedIssuer, uint256[] claimTopics);
    event TrustedIssuerRemoved(IClaimIssuer indexed trustedIssuer);
    event ClaimTopicsUpdated(IClaimIssuer indexed trustedIssuer, uint256[] claimTopics);

    /// @dev Issuers that are not trusted at the start.
    IClaimIssuer internal issuerA = IClaimIssuer(makeAddr("issuerA"));
    IClaimIssuer internal issuerB = IClaimIssuer(makeAddr("issuerB"));
    IClaimIssuer internal issuerC = IClaimIssuer(makeAddr("issuerC"));

    // ----- addTrustedIssuer -----

    function test_addTrustedIssuer_TrustsTheIssuerForItsTopics() public {
        uint256[] memory topics = _uintArray(CLAIM_TOPIC, 66);

        vm.expectEmit(address(trustedIssuersRegistry));
        emit TrustedIssuerAdded(issuerA, topics);
        vm.prank(deployer);
        trustedIssuersRegistry.addTrustedIssuer(issuerA, topics);

        assertTrue(trustedIssuersRegistry.isTrustedIssuer(address(issuerA)), "issuer A should be trusted");
        assertEq(trustedIssuersRegistry.getTrustedIssuerClaimTopics(issuerA), topics, "topics of issuer A");
        assertTrue(trustedIssuersRegistry.hasClaimTopic(address(issuerA), 66), "issuer A should be trusted for 66");
        IClaimIssuer[] memory issuersOfTheTopic = trustedIssuersRegistry.getTrustedIssuersForClaimTopic(CLAIM_TOPIC);
        assertEq(issuersOfTheTopic.length, 2, "two issuers should be trusted for CLAIM_TOPIC");
        assertEq(address(issuersOfTheTopic[1]), address(issuerA), "issuer A should come after the suite's issuer");
    }

    function test_addTrustedIssuer_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trustedIssuersRegistry.addTrustedIssuer(issuerA, _uintArray(10));
    }

    function test_addTrustedIssuer_RevertWhen_IssuerIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        trustedIssuersRegistry.addTrustedIssuer(IClaimIssuer(address(0)), _uintArray(10));
    }

    function test_addTrustedIssuer_RevertWhen_IssuerIsAlreadyTrusted() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("trusted Issuer already exists"));
        trustedIssuersRegistry.addTrustedIssuer(claimIssuer, _uintArray(CLAIM_TOPIC));
    }

    function test_addTrustedIssuer_RevertWhen_ClaimTopicsAreEmpty() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("trusted claim topics cannot be empty"));
        trustedIssuersRegistry.addTrustedIssuer(issuerA, new uint256[](0));
    }

    function test_addTrustedIssuer_RevertWhen_MoreThanFifteenClaimTopics() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("cannot have more than 15 claim topics"));
        trustedIssuersRegistry.addTrustedIssuer(issuerA, _firstTopics(MAX_TOPICS_PER_ISSUER + 1));
    }

    function test_addTrustedIssuer_RevertWhen_FiftyIssuersAreAlreadyTrusted() public {
        // The suite already trusts its ClaimIssuer: add 49 issuers to reach the limit.
        vm.startPrank(deployer);
        for (uint256 i = 1; i < MAX_TRUSTED_ISSUERS; ++i) {
            address issuer = makeAddr(string.concat("trustedIssuer", vm.toString(i)));
            trustedIssuersRegistry.addTrustedIssuer(IClaimIssuer(issuer), _uintArray(10));
        }
        assertEq(trustedIssuersRegistry.getTrustedIssuers().length, MAX_TRUSTED_ISSUERS, "the registry is full");

        vm.expectRevert(bytes("cannot have more than 50 trusted issuers"));
        trustedIssuersRegistry.addTrustedIssuer(issuerA, _uintArray(10));
        vm.stopPrank();
    }

    // ----- removeTrustedIssuer -----

    /// @dev The registry fills the gap with the last issuer, so the order of the others can change.
    function test_removeTrustedIssuer_RemovesTheIssuerFromTheTrustedList() public {
        vm.startPrank(deployer);
        trustedIssuersRegistry.addTrustedIssuer(issuerA, _uintArray(66, 100, 10));
        trustedIssuersRegistry.addTrustedIssuer(issuerB, _uintArray(10, 42));
        trustedIssuersRegistry.addTrustedIssuer(issuerC, _uintArray(42, 66, 10));
        vm.stopPrank();

        vm.expectEmit(address(trustedIssuersRegistry));
        emit TrustedIssuerRemoved(issuerB);
        vm.prank(deployer);
        trustedIssuersRegistry.removeTrustedIssuer(issuerB);

        assertFalse(trustedIssuersRegistry.isTrustedIssuer(address(issuerB)), "issuer B should no longer be trusted");
        IClaimIssuer[] memory trustedIssuers = trustedIssuersRegistry.getTrustedIssuers();
        assertEq(trustedIssuers.length, 3, "three issuers should remain");
        assertEq(address(trustedIssuers[0]), address(claimIssuer), "first issuer");
        assertEq(address(trustedIssuers[1]), address(issuerA), "second issuer");
        assertEq(address(trustedIssuers[2]), address(issuerC), "the last issuer should take the removed slot");
    }

    function test_removeTrustedIssuer_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trustedIssuersRegistry.removeTrustedIssuer(claimIssuer);
    }

    function test_removeTrustedIssuer_RevertWhen_IssuerIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        trustedIssuersRegistry.removeTrustedIssuer(IClaimIssuer(address(0)));
    }

    function test_removeTrustedIssuer_RevertWhen_IssuerIsNotTrusted() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("NOT a trusted issuer"));
        trustedIssuersRegistry.removeTrustedIssuer(issuerA);
    }

    // ----- updateIssuerClaimTopics -----

    function test_updateIssuerClaimTopics_ReplacesTheTopicsOfTheIssuer() public {
        uint256[] memory newTopics = _uintArray(66, 100);

        vm.expectEmit(address(trustedIssuersRegistry));
        emit ClaimTopicsUpdated(claimIssuer, newTopics);
        vm.prank(deployer);
        trustedIssuersRegistry.updateIssuerClaimTopics(claimIssuer, newTopics);

        assertEq(trustedIssuersRegistry.getTrustedIssuerClaimTopics(claimIssuer), newTopics, "stored topics");
        assertTrue(trustedIssuersRegistry.hasClaimTopic(address(claimIssuer), 66), "topic 66 should be trusted");
        assertTrue(trustedIssuersRegistry.hasClaimTopic(address(claimIssuer), 100), "topic 100 should be trusted");
        assertFalse(
            trustedIssuersRegistry.hasClaimTopic(address(claimIssuer), CLAIM_TOPIC),
            "the previous topic should no longer be trusted"
        );
    }

    /// @dev The registry also keeps, for each topic, the list of issuers trusted for it. Here the updated issuer is
    ///  second in the list of CLAIM_TOPIC, so the update has to look past the first entry to remove it.
    function test_updateIssuerClaimTopics_RemovesAnIssuerListedAfterAnother() public {
        vm.startPrank(deployer);
        trustedIssuersRegistry.addTrustedIssuer(issuerA, _uintArray(CLAIM_TOPIC));

        trustedIssuersRegistry.updateIssuerClaimTopics(issuerA, _uintArray(66));
        vm.stopPrank();

        IClaimIssuer[] memory issuersOfTheTopic = trustedIssuersRegistry.getTrustedIssuersForClaimTopic(CLAIM_TOPIC);
        assertEq(issuersOfTheTopic.length, 1, "one issuer should be left under CLAIM_TOPIC");
        assertEq(address(issuersOfTheTopic[0]), address(claimIssuer), "the suite's issuer should stay");
        assertTrue(trustedIssuersRegistry.hasClaimTopic(address(issuerA), 66), "issuer A should be trusted for 66");
    }

    function test_updateIssuerClaimTopics_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trustedIssuersRegistry.updateIssuerClaimTopics(claimIssuer, _uintArray(10));
    }

    function test_updateIssuerClaimTopics_RevertWhen_IssuerIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        trustedIssuersRegistry.updateIssuerClaimTopics(IClaimIssuer(address(0)), _uintArray(10));
    }

    function test_updateIssuerClaimTopics_RevertWhen_IssuerIsNotTrusted() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("NOT a trusted issuer"));
        trustedIssuersRegistry.updateIssuerClaimTopics(issuerA, _uintArray(10));
    }

    function test_updateIssuerClaimTopics_RevertWhen_MoreThanFifteenClaimTopics() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("cannot have more than 15 claim topics"));
        trustedIssuersRegistry.updateIssuerClaimTopics(claimIssuer, _firstTopics(MAX_TOPICS_PER_ISSUER + 1));
    }

    function test_updateIssuerClaimTopics_RevertWhen_ClaimTopicsAreEmpty() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("claim topics cannot be empty"));
        trustedIssuersRegistry.updateIssuerClaimTopics(claimIssuer, new uint256[](0));
    }

    // ----- getTrustedIssuerClaimTopics -----

    function test_getTrustedIssuerClaimTopics_ReturnsTheTopicsOfTheIssuer() public view {
        assertEq(
            trustedIssuersRegistry.getTrustedIssuerClaimTopics(claimIssuer),
            _uintArray(CLAIM_TOPIC),
            "topics of the suite's issuer"
        );
    }

    function test_getTrustedIssuerClaimTopics_RevertWhen_IssuerIsNotTrusted() public {
        vm.expectRevert(bytes("trusted Issuer doesn't exist"));
        trustedIssuersRegistry.getTrustedIssuerClaimTopics(issuerA);
    }

    // ----- Helpers -----

    /// @dev The first `_count` topic numbers: 0, 1, ..., `_count` - 1.
    function _firstTopics(uint256 _count) private pure returns (uint256[] memory topics) {
        topics = new uint256[](_count);
        for (uint256 i = 0; i < _count; ++i) {
            topics[i] = i;
        }
    }

}
