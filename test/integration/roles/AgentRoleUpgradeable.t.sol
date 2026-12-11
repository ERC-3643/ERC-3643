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

/// @title AgentRoleUpgradeableTest
/// @notice Tests AgentRoleUpgradeable, the agent list that the token, the identity registry and its storage inherit.
/// @dev Runs on the suite's token, from the suite of {TREXSuiteTest}: `deployer` owns the token and `tokenAgent` is
///  its only agent. The same code backs the agent lists of the registries.
contract AgentRoleUpgradeableTest is TREXSuiteTest {

    /// @dev Copies of the events of AgentRoleUpgradeable that the tests expect. Solidity 0.8.17 cannot emit an event
    ///  declared in another contract (`emit AgentRoleUpgradeable.Event` needs 0.8.21), so `vm.expectEmit` is given
    ///  these.
    event AgentAdded(address indexed _agent);
    event AgentRemoved(address indexed _agent);

    // ----- isAgent -----

    function test_isAgent_ReturnsWhetherTheAccountIsAnAgent() public view {
        assertTrue(token.isAgent(tokenAgent), "tokenAgent should be an agent");
        assertFalse(token.isAgent(anotherWallet), "anotherWallet should not be an agent");
    }

    function test_isAgent_RevertWhen_AccountIsTheZeroAddress() public {
        vm.expectRevert(bytes("Roles: account is the zero address"));
        token.isAgent(address(0));
    }

    // ----- addAgent -----

    function test_addAgent_AddsTheAgent() public {
        vm.expectEmit(address(token));
        emit AgentAdded(anotherWallet);
        vm.prank(deployer);
        token.addAgent(anotherWallet);

        assertTrue(token.isAgent(anotherWallet), "anotherWallet should be an agent");
    }

    function test_addAgent_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        token.addAgent(anotherWallet);
    }

    function test_addAgent_RevertWhen_AgentIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        token.addAgent(address(0));
    }

    // ----- removeAgent -----

    function test_removeAgent_RemovesTheAgent() public {
        vm.expectEmit(address(token));
        emit AgentRemoved(tokenAgent);
        vm.prank(deployer);
        token.removeAgent(tokenAgent);

        assertFalse(token.isAgent(tokenAgent), "tokenAgent should no longer be an agent");
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.pause();
    }

    function test_removeAgent_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        token.removeAgent(tokenAgent);
    }

    function test_removeAgent_RevertWhen_AgentIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        token.removeAgent(address(0));
    }

}
