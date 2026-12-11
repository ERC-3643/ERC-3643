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

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title ClaimTopicsRegistryFuzzTest
/// @notice Checks that the required topics form a set of at most 15 topics: adding, removing and re-adding any topic
///  keeps every topic listed once.
/// @dev Each test takes random inputs from Forge and runs 2,000 times; `bound` maps a random input into the range the
///  property needs. Starts from the suite of {TREXSuiteTest}. The registry requires CLAIM_TOPIC at the start.
contract ClaimTopicsRegistryFuzzTest is TREXSuiteTest {

    /// @dev The registry refuses a 16th required topic.
    uint256 internal constant MAX_TOPICS = 15;

    function testFuzz_addClaimTopic_ListsTheTopicOnce(uint256 _topic) public {
        vm.assume(_topic != CLAIM_TOPIC);

        vm.prank(deployer);
        claimTopicsRegistry.addClaimTopic(_topic);

        assertEq(_occurrences(_topic), 1, "the topic is listed once");
        assertEq(claimTopicsRegistry.getClaimTopics().length, 2, "the suite topic and the new one");
    }

    function testFuzz_addClaimTopic_RevertWhen_TheTopicIsAlreadyRequired(uint256 _topic) public {
        vm.startPrank(deployer);
        if (_topic != CLAIM_TOPIC) {
            claimTopicsRegistry.addClaimTopic(_topic);
        }

        vm.expectRevert(bytes("claimTopic already exists"));
        claimTopicsRegistry.addClaimTopic(_topic);
        vm.stopPrank();
    }

    /// @dev Topics 1..14 plus the suite's own topic reach the limit; any further topic is refused.
    function testFuzz_addClaimTopic_RevertWhen_FifteenTopicsAreRequired(uint256 _topic) public {
        vm.startPrank(deployer);
        for (uint256 topic = 1; topic < MAX_TOPICS; ++topic) {
            claimTopicsRegistry.addClaimTopic(topic);
        }

        vm.expectRevert(bytes("cannot require more than 15 topics"));
        claimTopicsRegistry.addClaimTopic(_topic);
        vm.stopPrank();
    }

    /// @dev Removing the topic at any position drops only that topic, and the topic can then be required again.
    function testFuzz_removeClaimTopic_DropsOnlyThatTopic(uint256 _count, uint256 _position) public {
        uint256 count = bound(_count, 1, MAX_TOPICS - 1);
        uint256 position = bound(_position, 1, count);
        vm.startPrank(deployer);
        for (uint256 topic = 1; topic <= count; ++topic) {
            claimTopicsRegistry.addClaimTopic(topic);
        }

        claimTopicsRegistry.removeClaimTopic(position);

        assertEq(_occurrences(position), 0, "the removed topic is gone");
        assertEq(claimTopicsRegistry.getClaimTopics().length, count, "one topic less");
        for (uint256 topic = 1; topic <= count; ++topic) {
            if (topic != position) {
                assertEq(_occurrences(topic), 1, "the other topics stay listed once");
            }
        }
        assertEq(_occurrences(CLAIM_TOPIC), 1, "the suite topic stays");

        claimTopicsRegistry.addClaimTopic(position);
        vm.stopPrank();
        assertEq(_occurrences(position), 1, "the removed topic can be required again");
    }

    /// @dev Removing a topic that is not required changes nothing and does not revert.
    function testFuzz_removeClaimTopic_IgnoresATopicThatIsNotRequired(uint256 _topic) public {
        vm.assume(_topic != CLAIM_TOPIC);

        vm.prank(deployer);
        claimTopicsRegistry.removeClaimTopic(_topic);

        uint256[] memory topics = claimTopicsRegistry.getClaimTopics();
        assertEq(topics.length, 1, "one topic");
        assertEq(topics[0], CLAIM_TOPIC, "the suite topic");
    }

    // ----- Helpers -----

    /// @dev How many times `_topic` is in the list of required topics.
    function _occurrences(uint256 _topic) private view returns (uint256 count) {
        uint256[] memory topics = claimTopicsRegistry.getClaimTopics();
        for (uint256 i = 0; i < topics.length; ++i) {
            if (topics[i] == _topic) {
                ++count;
            }
        }
    }

}
