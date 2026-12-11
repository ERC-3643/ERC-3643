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

/// @dev The batch entry points of the token: each applies the single operation to every entry, as the agent.
contract TokenBatchOperationsTest is TREXSuiteTest {

    /// @dev Mirror IERC20 and IToken: solc 0.8.17 cannot emit an event through its interface name.
    event Transfer(address indexed from, address indexed to, uint256 value);
    event AddressFrozen(address indexed _userAddress, bool indexed _isFrozen, address indexed _owner);
    event TokensFrozen(address indexed _userAddress, uint256 _amount);
    event TokensUnfrozen(address indexed _userAddress, uint256 _amount);

    function test_batchMint_MintsEveryAmount() public {
        vm.expectEmit(address(token));
        emit Transfer(address(0), aliceWallet, 10);
        vm.expectEmit(address(token));
        emit Transfer(address(0), bobWallet, 20);
        vm.prank(tokenAgent);
        token.batchMint(_aliceAndBob(), _uintArray(10, 20));

        assertEq(token.balanceOf(aliceWallet), ALICE_INITIAL_BALANCE + 10, "alice");
        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE + 20, "bob");
    }

    function test_batchBurn_BurnsEveryAmount() public {
        vm.prank(tokenAgent);
        token.batchBurn(_aliceAndBob(), _uintArray(10, 20));

        assertEq(token.balanceOf(aliceWallet), ALICE_INITIAL_BALANCE - 10, "alice");
        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE - 20, "bob");
        assertEq(token.totalSupply(), ALICE_INITIAL_BALANCE + BOB_INITIAL_BALANCE - 30, "supply");
    }

    function test_batchForcedTransfer_MovesEveryAmount() public {
        address[] memory froms = _aliceAndBob();
        address[] memory tos = new address[](2);
        tos[0] = bobWallet;
        tos[1] = aliceWallet;

        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, bobWallet, 100);
        vm.expectEmit(address(token));
        emit Transfer(bobWallet, aliceWallet, 30);
        vm.prank(tokenAgent);
        token.batchForcedTransfer(froms, tos, _uintArray(100, 30));

        assertEq(token.balanceOf(aliceWallet), ALICE_INITIAL_BALANCE - 70, "alice");
        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE + 70, "bob");
    }

    function test_batchSetAddressFrozen_SetsEveryFlag() public {
        bool[] memory flags = new bool[](2);
        flags[0] = true;
        flags[1] = false;

        vm.expectEmit(address(token));
        emit AddressFrozen(aliceWallet, true, tokenAgent);
        vm.expectEmit(address(token));
        emit AddressFrozen(bobWallet, false, tokenAgent);
        vm.prank(tokenAgent);
        token.batchSetAddressFrozen(_aliceAndBob(), flags);

        assertTrue(token.isFrozen(aliceWallet), "alice frozen");
        assertFalse(token.isFrozen(bobWallet), "bob not frozen");
    }

    function test_batchFreezePartialTokens_FreezesEveryAmount() public {
        vm.expectEmit(address(token));
        emit TokensFrozen(aliceWallet, 10);
        vm.expectEmit(address(token));
        emit TokensFrozen(bobWallet, 20);
        vm.prank(tokenAgent);
        token.batchFreezePartialTokens(_aliceAndBob(), _uintArray(10, 20));

        assertEq(token.getFrozenTokens(aliceWallet), 10, "alice");
        assertEq(token.getFrozenTokens(bobWallet), 20, "bob");
    }

    function test_batchUnfreezePartialTokens_UnfreezesEveryAmount() public {
        vm.startPrank(tokenAgent);
        token.batchFreezePartialTokens(_aliceAndBob(), _uintArray(10, 20));

        vm.expectEmit(address(token));
        emit TokensUnfrozen(aliceWallet, 4);
        vm.expectEmit(address(token));
        emit TokensUnfrozen(bobWallet, 20);
        token.batchUnfreezePartialTokens(_aliceAndBob(), _uintArray(4, 20));
        vm.stopPrank();

        assertEq(token.getFrozenTokens(aliceWallet), 6, "alice");
        assertEq(token.getFrozenTokens(bobWallet), 0, "bob");
    }

    function _aliceAndBob() private view returns (address[] memory wallets) {
        wallets = new address[](2);
        wallets[0] = aliceWallet;
        wallets[1] = bobWallet;
    }

}
