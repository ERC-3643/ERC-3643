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

import { AgentRole } from "contracts/roles/AgentRole.sol";

contract AgentRoleTest is Test {

    /// @dev Mirror AgentRole: solc 0.8.17 cannot emit an event through its contract name.
    event AgentAdded(address indexed _agent);
    event AgentRemoved(address indexed _agent);

    address internal ownerWallet = makeAddr("ownerWallet");
    address internal aliceWallet = makeAddr("aliceWallet");
    address internal bobWallet = makeAddr("bobWallet");

    AgentRole internal agentRole;

    function setUp() public {
        vm.prank(ownerWallet);
        agentRole = new AgentRole();
    }

    // ----- addAgent -----

    function test_addAgent_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(bobWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        agentRole.addAgent(aliceWallet);
    }

    function test_addAgent_RevertWhen_AgentIsTheZeroAddress() public {
        vm.prank(ownerWallet);
        vm.expectRevert(bytes("invalid argument - zero address"));
        agentRole.addAgent(address(0));
    }

    function test_addAgent_RevertWhen_AddressIsAlreadyAnAgent() public {
        vm.startPrank(ownerWallet);
        agentRole.addAgent(aliceWallet);

        vm.expectRevert(bytes("Roles: account already has role"));
        agentRole.addAgent(aliceWallet);
        vm.stopPrank();
    }

    function test_addAgent_AddsTheAgent() public {
        vm.expectEmit(address(agentRole));
        emit AgentAdded(aliceWallet);

        vm.prank(ownerWallet);
        agentRole.addAgent(aliceWallet);

        assertTrue(agentRole.isAgent(aliceWallet), "alice should be an agent");
    }

    // ----- removeAgent -----

    function test_removeAgent_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(bobWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        agentRole.removeAgent(aliceWallet);
    }

    function test_removeAgent_RevertWhen_AgentIsTheZeroAddress() public {
        vm.prank(ownerWallet);
        vm.expectRevert(bytes("invalid argument - zero address"));
        agentRole.removeAgent(address(0));
    }

    function test_removeAgent_RevertWhen_AddressIsNotAnAgent() public {
        vm.prank(ownerWallet);
        vm.expectRevert(bytes("Roles: account does not have role"));
        agentRole.removeAgent(aliceWallet);
    }

    function test_removeAgent_RemovesTheAgent() public {
        vm.startPrank(ownerWallet);
        agentRole.addAgent(aliceWallet);

        vm.expectEmit(address(agentRole));
        emit AgentRemoved(aliceWallet);
        agentRole.removeAgent(aliceWallet);
        vm.stopPrank();

        assertFalse(agentRole.isAgent(aliceWallet), "alice should no longer be an agent");
    }

}
