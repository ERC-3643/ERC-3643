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

/// @title TokenRecoveryTest
/// @notice Tests wallet recovery: an agent moves an investor's tokens from a lost wallet to a new one.
/// @dev Starts from the suite of {TREXSuiteTest}: Bob is registered with his identity and holds BOB_INITIAL_BALANCE
///  tokens. A recovery is accepted only when the new wallet is a management key of the investor's identity, which
///  proves the investor controls it. The recovery registers the new wallet with the same identity and country, moves
///  the whole balance, carries over the frozen flag and the frozen tokens, and unregisters the lost wallet.
contract TokenRecoveryTest is TREXSuiteTest {

    /// @dev Copies of the events of IToken that the tests expect. Solidity 0.8.17 cannot emit an event declared in
    ///  another contract (`emit IToken.Event` needs 0.8.21), so `vm.expectEmit` is given these.
    event RecoverySuccess(address indexed _lostWallet, address indexed _newWallet, address indexed _investorOnchainID);
    event AddressFrozen(address indexed _userAddress, bool indexed _isFrozen, address indexed _owner);
    event TokensFrozen(address indexed _userAddress, uint256 _amount);

    /// @dev The wallet Bob recovers his tokens to. It has no role and no registration at the start.
    address internal bobNewWallet = makeAddr("bobNewWallet");

    // ----- recoveryAddress -----

    function test_recoveryAddress_MovesTheTokensAndTheRegistrationToTheNewWallet() public {
        _addKeyToBobsIdentity(bobNewWallet);

        vm.expectEmit(address(token));
        emit RecoverySuccess(bobWallet, bobNewWallet, address(bobIdentity));
        vm.prank(tokenAgent);
        token.recoveryAddress(bobWallet, bobNewWallet, address(bobIdentity));

        assertEq(token.balanceOf(bobWallet), 0, "balance of the lost wallet");
        assertEq(token.balanceOf(bobNewWallet), BOB_INITIAL_BALANCE, "balance of the new wallet");
        assertFalse(identityRegistry.contains(bobWallet), "the lost wallet should be unregistered");
        assertEq(address(identityRegistry.identity(bobNewWallet)), address(bobIdentity), "identity of the new wallet");
        assertEq(identityRegistry.investorCountry(bobNewWallet), BOB_COUNTRY, "country of the new wallet");
    }

    function test_recoveryAddress_FreezesTheNewWallet_WhenTheLostWalletIsFrozen() public {
        _addKeyToBobsIdentity(bobNewWallet);
        vm.prank(tokenAgent);
        token.setAddressFrozen(bobWallet, true);

        vm.expectEmit(address(token));
        emit AddressFrozen(bobNewWallet, true, tokenAgent);
        vm.expectEmit(address(token));
        emit RecoverySuccess(bobWallet, bobNewWallet, address(bobIdentity));
        vm.prank(tokenAgent);
        token.recoveryAddress(bobWallet, bobNewWallet, address(bobIdentity));

        assertTrue(token.isFrozen(bobNewWallet), "the new wallet should be frozen");
    }

    function test_recoveryAddress_FreezesTokensOnTheNewWallet_WhenTheLostWalletHasFrozenTokens() public {
        uint256 frozenAmount = 50;
        _addKeyToBobsIdentity(bobNewWallet);
        vm.prank(tokenAgent);
        token.freezePartialTokens(bobWallet, frozenAmount);

        vm.expectEmit(address(token));
        emit TokensFrozen(bobNewWallet, frozenAmount);
        vm.expectEmit(address(token));
        emit RecoverySuccess(bobWallet, bobNewWallet, address(bobIdentity));
        vm.prank(tokenAgent);
        token.recoveryAddress(bobWallet, bobNewWallet, address(bobIdentity));

        assertEq(token.getFrozenTokens(bobNewWallet), frozenAmount, "frozen tokens on the new wallet");
    }

    function test_recoveryAddress_RevertWhen_SenderIsNotAnAgent() public {
        _addKeyToBobsIdentity(bobNewWallet);

        vm.prank(bobNewWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.recoveryAddress(bobWallet, bobNewWallet, address(bobIdentity));
    }

    function test_recoveryAddress_RevertWhen_LostWalletHasNoBalance() public {
        vm.prank(bobWallet);
        token.transfer(aliceWallet, BOB_INITIAL_BALANCE);

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("no tokens to recover"));
        token.recoveryAddress(bobWallet, bobNewWallet, address(bobIdentity));
    }

    function test_recoveryAddress_RevertWhen_NewWalletIsNotAManagementKeyOfTheIdentity() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Recovery not possible"));
        token.recoveryAddress(bobWallet, bobNewWallet, address(bobIdentity));
    }

    // ----- Helpers -----

    /// @dev Bob adds `_wallet` as a management key of his identity, which makes it a valid recovery wallet.
    function _addKeyToBobsIdentity(address _wallet) private {
        vm.prank(bobWallet);
        bobIdentity.addKey(_keyHash(_wallet), MANAGEMENT_KEY, ECDSA_KEY_TYPE);
    }

}
