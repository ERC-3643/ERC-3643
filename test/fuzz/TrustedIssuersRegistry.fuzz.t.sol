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

/// @title TrustedIssuersRegistry property fuzzing
/// @notice The registry keeps two views of the same relation, issuer -> topics and topic -> issuers. For any list of
///         topics, duplicates included, an issuer appears under a topic exactly as many times as the topic appears in
///         the issuer's list, after an addition, an update and a removal alike.
contract TrustedIssuersRegistryFuzzTest is TREXSuiteTest {

    uint256 internal constant MAX_TOPICS_PER_ISSUER = 15;

    /// @dev Topics are drawn from a small range so that duplicates and overlaps between lists are frequent.
    uint256 internal constant TOPIC_RANGE = 8;

    IClaimIssuer internal issuer;

    function setUp() public override {
        super.setUp();
        issuer = IClaimIssuer(makeAddr("issuer"));
    }

    function testFuzz_addTrustedIssuer_IndexesTheIssuerUnderEachOfItsTopics(uint256[] memory _topicSeeds) public {
        uint256[] memory topics = _topics(_topicSeeds);

        vm.prank(deployer);
        trustedIssuersRegistry.addTrustedIssuer(issuer, topics);

        assertTrue(trustedIssuersRegistry.isTrustedIssuer(address(issuer)), "trusted");
        assertEq(trustedIssuersRegistry.getTrustedIssuerClaimTopics(issuer), topics, "stored topics");
        _assertBothViewsAgree(topics);
    }

    function testFuzz_updateIssuerClaimTopics_MovesTheIssuerToItsNewTopics(
        uint256[] memory _oldSeeds,
        uint256[] memory _newSeeds
    ) public {
        uint256[] memory oldTopics = _topics(_oldSeeds);
        uint256[] memory newTopics = _topics(_newSeeds);
        vm.startPrank(deployer);
        trustedIssuersRegistry.addTrustedIssuer(issuer, oldTopics);

        trustedIssuersRegistry.updateIssuerClaimTopics(issuer, newTopics);
        vm.stopPrank();

        assertEq(trustedIssuersRegistry.getTrustedIssuerClaimTopics(issuer), newTopics, "stored topics");
        _assertBothViewsAgree(newTopics);
    }

    function testFuzz_removeTrustedIssuer_RemovesTheIssuerFromEveryTopic(uint256[] memory _topicSeeds) public {
        uint256[] memory topics = _topics(_topicSeeds);
        vm.startPrank(deployer);
        trustedIssuersRegistry.addTrustedIssuer(issuer, topics);

        trustedIssuersRegistry.removeTrustedIssuer(issuer);
        vm.stopPrank();

        assertFalse(trustedIssuersRegistry.isTrustedIssuer(address(issuer)), "no longer trusted");
        for (uint256 topic = 0; topic < TOPIC_RANGE; ++topic) {
            assertEq(_listingsUnder(topic), 0, "no topic lists the issuer");
            assertFalse(trustedIssuersRegistry.hasClaimTopic(address(issuer), topic), "no topic left");
        }
        assertEq(trustedIssuersRegistry.getTrustedIssuers().length, 1, "only the suite issuer remains");
    }

    function testFuzz_addTrustedIssuer_RevertWhen_MoreThanFifteenTopics(uint256 _count) public {
        _count = bound(_count, MAX_TOPICS_PER_ISSUER + 1, 64);

        vm.prank(deployer);
        vm.expectRevert(bytes("cannot have more than 15 claim topics"));
        trustedIssuersRegistry.addTrustedIssuer(issuer, new uint256[](_count));
    }

    // ----- Helpers -----

    /// @dev Between 1 and 15 topics in [0, TOPIC_RANGE), taken from the fuzzed seeds.
    function _topics(uint256[] memory _seeds) private pure returns (uint256[] memory topics) {
        uint256 count = _seeds.length == 0 ? 1 : _seeds.length;
        if (count > MAX_TOPICS_PER_ISSUER) count = MAX_TOPICS_PER_ISSUER;
        topics = new uint256[](count);
        for (uint256 i = 0; i < count; ++i) {
            topics[i] = i < _seeds.length ? _seeds[i] % TOPIC_RANGE : 0;
        }
    }

    /// @dev For every topic of the range, the issuer is listed under it as many times as the topic is in `_topics`.
    function _assertBothViewsAgree(uint256[] memory _expectedTopics) private view {
        for (uint256 topic = 0; topic < TOPIC_RANGE; ++topic) {
            uint256 expected = _count(_expectedTopics, topic);
            assertEq(_listingsUnder(topic), expected, "topic -> issuers agrees with issuer -> topics");
            assertEq(trustedIssuersRegistry.hasClaimTopic(address(issuer), topic), expected > 0, "hasClaimTopic");
        }
    }

    function _listingsUnder(uint256 _topic) private view returns (uint256 listings) {
        IClaimIssuer[] memory issuers = trustedIssuersRegistry.getTrustedIssuersForClaimTopic(_topic);
        for (uint256 i = 0; i < issuers.length; ++i) {
            if (issuers[i] == issuer) ++listings;
        }
    }

    function _count(uint256[] memory _values, uint256 _value) private pure returns (uint256 occurrences) {
        for (uint256 i = 0; i < _values.length; ++i) {
            if (_values[i] == _value) ++occurrences;
        }
    }

}
