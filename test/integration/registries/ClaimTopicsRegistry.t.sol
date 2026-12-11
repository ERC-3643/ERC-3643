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

/// @title ClaimTopicsRegistryTest
/// @notice Tests the list of claim topics that investors must hold a valid claim for.
/// @dev Starts from the suite of {TREXSuiteTest}: `deployer` owns the registry, which requires CLAIM_TOPIC. Topic
///  numbers other than CLAIM_TOPIC are arbitrary.
contract ClaimTopicsRegistryTest is TREXSuiteTest {

    /// @dev The registry refuses a 16th required topic.
    uint256 internal constant MAX_CLAIM_TOPICS = 15;

    /// @dev Copies of the events of IClaimTopicsRegistry that the tests expect. Solidity 0.8.17 cannot emit an event
    ///  declared in another contract (`emit IClaimTopicsRegistry.Event` needs 0.8.21), so `vm.expectEmit` is given
    ///  these.
    event ClaimTopicAdded(uint256 indexed claimTopic);
    event ClaimTopicRemoved(uint256 indexed claimTopic);

    // ----- init -----

    function test_init_RevertWhen_AlreadyInitialized() public {
        vm.expectRevert(bytes("Initializable: contract is already initialized"));
        claimTopicsRegistry.init();
    }

    // ----- addClaimTopic -----

    function test_addClaimTopic_AddsTheTopicAfterTheOthers() public {
        vm.expectEmit(address(claimTopicsRegistry));
        emit ClaimTopicAdded(1);
        vm.prank(deployer);
        claimTopicsRegistry.addClaimTopic(1);

        assertEq(claimTopicsRegistry.getClaimTopics(), _uintArray(CLAIM_TOPIC, 1), "required topics");
    }

    function test_addClaimTopic_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        claimTopicsRegistry.addClaimTopic(1);
    }

    function test_addClaimTopic_RevertWhen_FifteenTopicsAreAlreadyRequired() public {
        // The suite already requires CLAIM_TOPIC: add topics 1 to 14 to reach the limit.
        vm.startPrank(deployer);
        for (uint256 topic = 1; topic < MAX_CLAIM_TOPICS; ++topic) {
            claimTopicsRegistry.addClaimTopic(topic);
        }
        assertEq(claimTopicsRegistry.getClaimTopics().length, MAX_CLAIM_TOPICS, "the registry is full");

        vm.expectRevert(bytes("cannot require more than 15 topics"));
        claimTopicsRegistry.addClaimTopic(MAX_CLAIM_TOPICS);
        vm.stopPrank();
    }

    function test_addClaimTopic_RevertWhen_TopicIsAlreadyRequired() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("claimTopic already exists"));
        claimTopicsRegistry.addClaimTopic(CLAIM_TOPIC);
    }

    // ----- removeClaimTopic -----

    /// @dev The registry fills the gap with the last topic, so the order of the others can change.
    function test_removeClaimTopic_RemovesTheTopic() public {
        vm.startPrank(deployer);
        claimTopicsRegistry.addClaimTopic(1);
        claimTopicsRegistry.addClaimTopic(2);

        vm.expectEmit(address(claimTopicsRegistry));
        emit ClaimTopicRemoved(CLAIM_TOPIC);
        claimTopicsRegistry.removeClaimTopic(CLAIM_TOPIC);
        vm.stopPrank();

        assertEq(claimTopicsRegistry.getClaimTopics(), _uintArray(2, 1), "the last topic should take the removed slot");
    }

    function test_removeClaimTopic_IgnoresATopicThatIsNotRequired() public {
        vm.prank(deployer);
        claimTopicsRegistry.removeClaimTopic(1);

        assertEq(claimTopicsRegistry.getClaimTopics(), _uintArray(CLAIM_TOPIC), "required topics are unchanged");
    }

    function test_removeClaimTopic_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        claimTopicsRegistry.removeClaimTopic(CLAIM_TOPIC);
    }

}
