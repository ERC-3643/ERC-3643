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

contract ClaimTopicsRegistryTest is TREXSuiteTest {

    /// @dev Mirrors IClaimTopicsRegistry: solc 0.8.17 cannot emit an event through its interface name.
    event ClaimTopicRemoved(uint256 indexed claimTopic);

    // ----- init -----

    function test_init_RevertWhen_AlreadyInitialized() public {
        vm.expectRevert(bytes("Initializable: contract is already initialized"));
        claimTopicsRegistry.init();
    }

    // ----- addClaimTopic -----

    function test_addClaimTopic_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        claimTopicsRegistry.addClaimTopic(1);
    }

    /// @dev The suite already requires CLAIM_TOPIC, so 14 more topics reach the limit of 15.
    function test_addClaimTopic_RevertWhen_FifteenTopicsAreAlreadyRequired() public {
        vm.startPrank(deployer);
        for (uint256 topic = 0; topic < 14; ++topic) {
            claimTopicsRegistry.addClaimTopic(topic);
        }

        vm.expectRevert(bytes("cannot require more than 15 topics"));
        claimTopicsRegistry.addClaimTopic(14);
        vm.stopPrank();
    }

    function test_addClaimTopic_RevertWhen_TopicIsAlreadyRequired() public {
        vm.startPrank(deployer);
        claimTopicsRegistry.addClaimTopic(1);

        vm.expectRevert(bytes("claimTopic already exists"));
        claimTopicsRegistry.addClaimTopic(1);
        vm.stopPrank();
    }

    // ----- removeClaimTopic -----

    function test_removeClaimTopic_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        claimTopicsRegistry.removeClaimTopic(1);
    }

    function test_removeClaimTopic_RemovesTheTopic() public {
        vm.startPrank(deployer);
        claimTopicsRegistry.addClaimTopic(1);
        claimTopicsRegistry.addClaimTopic(2);
        claimTopicsRegistry.addClaimTopic(3);

        vm.expectEmit(address(claimTopicsRegistry));
        emit ClaimTopicRemoved(2);
        claimTopicsRegistry.removeClaimTopic(2);
        vm.stopPrank();
    }

}
