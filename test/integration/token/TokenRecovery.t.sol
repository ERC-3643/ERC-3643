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

contract TokenRecoveryTest is TREXSuiteTest {

    /// @dev Mirror IToken: solc 0.8.17 cannot emit an event through its interface name.
    event RecoverySuccess(address indexed _lostWallet, address indexed _newWallet, address indexed _investorOnchainID);
    event AddressFrozen(address indexed _userAddress, bool indexed _isFrozen, address indexed _owner);
    event TokensFrozen(address indexed _userAddress, uint256 _amount);

    // ----- recoveryAddress -----

    function test_recoveryAddress_RevertWhen_SenderIsNotAnAgent() public {
        _addBobManagementKey(anotherWallet);

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.recoveryAddress(bobWallet, anotherWallet, address(bobIdentity));
    }

    function test_recoveryAddress_RevertWhen_LostWalletHasNoBalance() public {
        uint256 bobBalance = token.balanceOf(bobWallet);
        vm.prank(bobWallet);
        token.transfer(aliceWallet, bobBalance);

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("no tokens to recover"));
        token.recoveryAddress(bobWallet, anotherWallet, address(bobIdentity));
    }

    function test_recoveryAddress_RevertWhen_NewWalletIsNotAManagementKeyOfTheIdentity() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Recovery not possible"));
        token.recoveryAddress(bobWallet, anotherWallet, address(bobIdentity));
    }

    function test_recoveryAddress_RecoversAndFreezesTheNewWallet_WhenTheLostWalletIsFrozen() public {
        _addBobManagementKey(anotherWallet);
        vm.prank(tokenAgent);
        token.setAddressFrozen(bobWallet, true);

        vm.expectEmit(address(token));
        emit AddressFrozen(anotherWallet, true, tokenAgent);
        vm.expectEmit(address(token));
        emit RecoverySuccess(bobWallet, anotherWallet, address(bobIdentity));
        vm.prank(tokenAgent);
        token.recoveryAddress(bobWallet, anotherWallet, address(bobIdentity));

        assertTrue(token.isFrozen(anotherWallet), "the new wallet should be frozen");
    }

    function test_recoveryAddress_RecoversAndFreezesTokensOnTheNewWallet_WhenTheLostWalletHasFrozenTokens() public {
        _addBobManagementKey(anotherWallet);
        vm.prank(tokenAgent);
        token.freezePartialTokens(bobWallet, 50);

        vm.expectEmit(address(token));
        emit TokensFrozen(anotherWallet, 50);
        vm.expectEmit(address(token));
        emit RecoverySuccess(bobWallet, anotherWallet, address(bobIdentity));
        vm.prank(tokenAgent);
        token.recoveryAddress(bobWallet, anotherWallet, address(bobIdentity));

        assertEq(token.getFrozenTokens(anotherWallet), 50, "frozen tokens on the new wallet");
    }

    // ----- Helpers -----

    /// @dev Bob adds `_wallet` as a management key of his identity, which is what makes it a valid recovery wallet.
    function _addBobManagementKey(address _wallet) private {
        vm.prank(bobWallet);
        bobIdentity.addKey(_keyHash(_wallet), MANAGEMENT_KEY, ECDSA_KEY_TYPE);
    }

}
