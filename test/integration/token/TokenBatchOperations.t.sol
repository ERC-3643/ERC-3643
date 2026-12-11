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

/// @title TokenBatchOperationsTest
/// @notice Tests the batch versions of the agent's operations: each applies the single operation to every entry of
///  its arrays, in order.
/// @dev Starts from the suite of {TREXSuiteTest}: `tokenAgent` is agent of the token, Alice holds ALICE_INITIAL_BALANCE
///  tokens and Bob BOB_INITIAL_BALANCE. Each test acts on Alice (first entry) and Bob (second entry), with a different
///  amount for each so that a swapped entry would show.
contract TokenBatchOperationsTest is TREXSuiteTest {

    /// @dev The amounts for Alice and for Bob in every batch.
    uint256 internal constant ALICE_AMOUNT = 10;
    uint256 internal constant BOB_AMOUNT = 20;

    /// @dev Copies of the events of IERC20 and IToken that the tests expect. Solidity 0.8.17 cannot emit an event
    ///  declared in another contract (`emit IERC20.Event` needs 0.8.21), so `vm.expectEmit` is given these.
    event Transfer(address indexed from, address indexed to, uint256 value);
    event AddressFrozen(address indexed _userAddress, bool indexed _isFrozen, address indexed _owner);
    event TokensFrozen(address indexed _userAddress, uint256 _amount);
    event TokensUnfrozen(address indexed _userAddress, uint256 _amount);

    // ----- batchMint -----

    function test_batchMint_MintsEveryAmount() public {
        vm.expectEmit(address(token));
        emit Transfer(address(0), aliceWallet, ALICE_AMOUNT);
        vm.expectEmit(address(token));
        emit Transfer(address(0), bobWallet, BOB_AMOUNT);
        vm.prank(tokenAgent);
        token.batchMint(_aliceAndBob(), _amounts());

        assertEq(token.balanceOf(aliceWallet), ALICE_INITIAL_BALANCE + ALICE_AMOUNT, "balance of alice");
        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE + BOB_AMOUNT, "balance of bob");
    }

    // ----- batchBurn -----

    function test_batchBurn_BurnsEveryAmount() public {
        vm.prank(tokenAgent);
        token.batchBurn(_aliceAndBob(), _amounts());

        assertEq(token.balanceOf(aliceWallet), ALICE_INITIAL_BALANCE - ALICE_AMOUNT, "balance of alice");
        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE - BOB_AMOUNT, "balance of bob");
    }

    // ----- batchForcedTransfer -----

    /// @dev Alice sends ALICE_AMOUNT to Bob and Bob sends BOB_AMOUNT to Alice.
    function test_batchForcedTransfer_MakesEveryTransfer() public {
        address[] memory senders = _aliceAndBob();
        address[] memory recipients = new address[](2);
        recipients[0] = bobWallet;
        recipients[1] = aliceWallet;

        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, bobWallet, ALICE_AMOUNT);
        vm.expectEmit(address(token));
        emit Transfer(bobWallet, aliceWallet, BOB_AMOUNT);
        vm.prank(tokenAgent);
        token.batchForcedTransfer(senders, recipients, _amounts());

        assertEq(token.balanceOf(aliceWallet), ALICE_INITIAL_BALANCE - ALICE_AMOUNT + BOB_AMOUNT, "balance of alice");
        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE - BOB_AMOUNT + ALICE_AMOUNT, "balance of bob");
    }

    // ----- batchSetAddressFrozen -----

    function test_batchSetAddressFrozen_SetsEveryFlag() public {
        bool[] memory frozenFlags = new bool[](2);
        frozenFlags[0] = true;
        frozenFlags[1] = false;

        vm.expectEmit(address(token));
        emit AddressFrozen(aliceWallet, true, tokenAgent);
        vm.expectEmit(address(token));
        emit AddressFrozen(bobWallet, false, tokenAgent);
        vm.prank(tokenAgent);
        token.batchSetAddressFrozen(_aliceAndBob(), frozenFlags);

        assertTrue(token.isFrozen(aliceWallet), "alice should be frozen");
        assertFalse(token.isFrozen(bobWallet), "bob should not be frozen");
    }

    // ----- batchFreezePartialTokens -----

    function test_batchFreezePartialTokens_FreezesEveryAmount() public {
        vm.expectEmit(address(token));
        emit TokensFrozen(aliceWallet, ALICE_AMOUNT);
        vm.expectEmit(address(token));
        emit TokensFrozen(bobWallet, BOB_AMOUNT);
        vm.prank(tokenAgent);
        token.batchFreezePartialTokens(_aliceAndBob(), _amounts());

        assertEq(token.getFrozenTokens(aliceWallet), ALICE_AMOUNT, "frozen tokens of alice");
        assertEq(token.getFrozenTokens(bobWallet), BOB_AMOUNT, "frozen tokens of bob");
    }

    // ----- batchUnfreezePartialTokens -----

    /// @dev Unfreezes part of Alice's frozen tokens and all of Bob's.
    function test_batchUnfreezePartialTokens_UnfreezesEveryAmount() public {
        uint256 aliceUnfrozenAmount = 4;
        vm.startPrank(tokenAgent);
        token.batchFreezePartialTokens(_aliceAndBob(), _amounts());

        vm.expectEmit(address(token));
        emit TokensUnfrozen(aliceWallet, aliceUnfrozenAmount);
        vm.expectEmit(address(token));
        emit TokensUnfrozen(bobWallet, BOB_AMOUNT);
        token.batchUnfreezePartialTokens(_aliceAndBob(), _uintArray(aliceUnfrozenAmount, BOB_AMOUNT));
        vm.stopPrank();

        assertEq(token.getFrozenTokens(aliceWallet), ALICE_AMOUNT - aliceUnfrozenAmount, "frozen tokens of alice");
        assertEq(token.getFrozenTokens(bobWallet), 0, "frozen tokens of bob");
    }

    // ----- Helpers -----

    /// @dev The wallets of every batch: Alice, then Bob.
    function _aliceAndBob() private view returns (address[] memory wallets) {
        wallets = new address[](2);
        wallets[0] = aliceWallet;
        wallets[1] = bobWallet;
    }

    /// @dev The amounts of every batch: ALICE_AMOUNT, then BOB_AMOUNT.
    function _amounts() private pure returns (uint256[] memory amounts) {
        amounts = _uintArray(ALICE_AMOUNT, BOB_AMOUNT);
    }

}
