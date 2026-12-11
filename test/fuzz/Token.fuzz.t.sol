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

import { stdError } from "@forge-std/StdError.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title TokenFuzzTest
/// @notice Checks the token's balance, allowance and freeze arithmetic for any amount.
/// @dev Each test takes random inputs from Forge and runs 2,000 times. `bound` maps a random input into the range the
///  property needs, and the bounded value gets a name of its own. Starts from the suite of {TREXSuiteTest}: Alice
///  and Bob are verified, Alice holds ALICE_INITIAL_BALANCE tokens and Bob BOB_INITIAL_BALANCE, the token is unpaused.
contract TokenFuzzTest is TREXSuiteTest {

    /// @dev Upper bound of the fuzzed amounts: large enough for any real supply, far from overflowing a sum.
    uint256 internal constant MAX_AMOUNT = 1e30;

    // ----- mint / burn -----

    function testFuzz_mint_IncreasesTheSupplyAndTheBalanceByTheAmount(uint256 _amount) public {
        uint256 amount = bound(_amount, 0, MAX_AMOUNT);
        uint256 supplyBefore = token.totalSupply();
        uint256 balanceBefore = token.balanceOf(aliceWallet);

        vm.prank(tokenAgent);
        token.mint(aliceWallet, amount);

        assertEq(token.totalSupply(), supplyBefore + amount, "supply");
        assertEq(token.balanceOf(aliceWallet), balanceBefore + amount, "balance");
    }

    /// @dev The shortfall is the part of the burn that the free balance (balance minus frozen tokens) cannot cover.
    function testFuzz_burn_UnfreezesExactlyTheShortfall(uint256 _minted, uint256 _frozen, uint256 _burned) public {
        uint256 minted = bound(_minted, 0, MAX_AMOUNT);
        uint256 balance = ALICE_INITIAL_BALANCE + minted;
        uint256 frozen = bound(_frozen, 0, balance);
        uint256 burned = bound(_burned, 0, balance);
        uint256 supplyBefore = token.totalSupply() + minted;
        _mintAndFreeze(aliceWallet, minted, frozen);

        vm.prank(tokenAgent);
        token.burn(aliceWallet, burned);

        // Burning more than the free balance unfreezes the shortfall first.
        uint256 shortfall = _shortfall(burned, balance - frozen);
        assertEq(token.getFrozenTokens(aliceWallet), frozen - shortfall, "frozen tokens after the burn");
        assertEq(token.balanceOf(aliceWallet), balance - burned, "balance after the burn");
        assertEq(token.totalSupply(), supplyBefore - burned, "supply after the burn");
    }

    function testFuzz_burn_RevertWhen_AmountExceedsTheBalance(uint256 _excess) public {
        uint256 excess = bound(_excess, 1, MAX_AMOUNT);

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("cannot burn more than balance"));
        token.burn(aliceWallet, ALICE_INITIAL_BALANCE + excess);
    }

    // ----- transfer -----

    function testFuzz_transfer_MovesExactlyTheAmountAndKeepsTheSupply(uint256 _amount) public {
        uint256 amount = bound(_amount, 0, ALICE_INITIAL_BALANCE);
        uint256 supplyBefore = token.totalSupply();

        vm.prank(aliceWallet);
        assertTrue(token.transfer(bobWallet, amount), "transfer should return true");

        assertEq(token.balanceOf(aliceWallet), ALICE_INITIAL_BALANCE - amount, "sender balance");
        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE + amount, "recipient balance");
        assertEq(token.totalSupply(), supplyBefore, "supply");
    }

    function testFuzz_batchTransfer_MovesTheSumOfTheAmounts(uint256 _first, uint256 _second) public {
        uint256 first = bound(_first, 0, ALICE_INITIAL_BALANCE);
        uint256 second = bound(_second, 0, ALICE_INITIAL_BALANCE - first);
        address[] memory recipients = new address[](2);
        recipients[0] = bobWallet;
        recipients[1] = bobWallet;

        vm.prank(aliceWallet);
        token.batchTransfer(recipients, _uintArray(first, second));

        assertEq(token.balanceOf(aliceWallet), ALICE_INITIAL_BALANCE - first - second, "sender balance");
        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE + first + second, "recipient balance");
    }

    function testFuzz_transfer_RevertWhen_AmountExceedsTheFreeBalance(uint256 _frozen, uint256 _amount) public {
        uint256 frozen = bound(_frozen, 0, ALICE_INITIAL_BALANCE);
        uint256 freeBalance = ALICE_INITIAL_BALANCE - frozen;
        uint256 amount = bound(_amount, freeBalance + 1, MAX_AMOUNT);
        _mintAndFreeze(aliceWallet, 0, frozen);

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Insufficient Balance"));
        token.transfer(bobWallet, amount);
    }

    // ----- allowances -----

    function testFuzz_transferFrom_SpendsExactlyTheAmountFromTheAllowance(uint256 _allowance, uint256 _amount) public {
        uint256 allowance = bound(_allowance, 0, MAX_AMOUNT);
        uint256 amount = bound(_amount, 0, _min(allowance, ALICE_INITIAL_BALANCE));
        vm.prank(aliceWallet);
        token.approve(anotherWallet, allowance);

        vm.prank(anotherWallet);
        token.transferFrom(aliceWallet, bobWallet, amount);

        assertEq(token.allowance(aliceWallet, anotherWallet), allowance - amount, "allowance left");
        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE + amount, "recipient balance");
    }

    function testFuzz_increaseAllowance_AddsToTheAllowance(uint256 _initial, uint256 _added) public {
        uint256 initial = bound(_initial, 0, MAX_AMOUNT);
        uint256 added = bound(_added, 0, MAX_AMOUNT);
        vm.startPrank(aliceWallet);
        token.approve(anotherWallet, initial);
        token.increaseAllowance(anotherWallet, added);
        vm.stopPrank();

        assertEq(token.allowance(aliceWallet, anotherWallet), initial + added, "allowance");
    }

    function testFuzz_decreaseAllowance_SubtractsFromTheAllowance(uint256 _initial, uint256 _subtracted) public {
        uint256 initial = bound(_initial, 0, MAX_AMOUNT);
        uint256 subtracted = bound(_subtracted, 0, initial);
        vm.startPrank(aliceWallet);
        token.approve(anotherWallet, initial);
        token.decreaseAllowance(anotherWallet, subtracted);
        vm.stopPrank();

        assertEq(token.allowance(aliceWallet, anotherWallet), initial - subtracted, "allowance");
    }

    function testFuzz_transferFrom_RevertWhen_AmountExceedsTheAllowance(uint256 _allowance, uint256 _amount) public {
        uint256 allowance = bound(_allowance, 0, ALICE_INITIAL_BALANCE - 1);
        uint256 amount = bound(_amount, allowance + 1, ALICE_INITIAL_BALANCE);
        vm.prank(aliceWallet);
        token.approve(anotherWallet, allowance);

        vm.prank(anotherWallet);
        vm.expectRevert(stdError.arithmeticError);
        token.transferFrom(aliceWallet, bobWallet, amount);
    }

    function testFuzz_decreaseAllowance_RevertWhen_BelowZero(uint256 _initial, uint256 _subtracted) public {
        uint256 initial = bound(_initial, 0, MAX_AMOUNT);
        uint256 subtracted = bound(_subtracted, initial + 1, MAX_AMOUNT + 1);
        vm.startPrank(aliceWallet);
        token.approve(anotherWallet, initial);

        vm.expectRevert(stdError.arithmeticError);
        token.decreaseAllowance(anotherWallet, subtracted);
        vm.stopPrank();
    }

    // ----- freeze / unfreeze -----

    function testFuzz_freezePartialTokens_NeverExceedsTheBalance(uint256 _minted, uint256 _frozen) public {
        uint256 minted = bound(_minted, 0, MAX_AMOUNT);
        uint256 frozen = bound(_frozen, 0, ALICE_INITIAL_BALANCE + minted);

        _mintAndFreeze(aliceWallet, minted, frozen);

        assertEq(token.getFrozenTokens(aliceWallet), frozen, "frozen tokens");
        assertLe(token.getFrozenTokens(aliceWallet), token.balanceOf(aliceWallet), "frozen tokens <= balance");
    }

    function testFuzz_unfreezePartialTokens_ReleasesExactlyTheAmount(uint256 _frozen, uint256 _unfrozen) public {
        uint256 frozen = bound(_frozen, 0, ALICE_INITIAL_BALANCE);
        uint256 unfrozen = bound(_unfrozen, 0, frozen);
        _mintAndFreeze(aliceWallet, 0, frozen);

        vm.prank(tokenAgent);
        token.unfreezePartialTokens(aliceWallet, unfrozen);

        assertEq(token.getFrozenTokens(aliceWallet), frozen - unfrozen, "frozen tokens");
    }

    /// @dev Freezing in two steps is checked against the balance as a whole, not each step on its own.
    function testFuzz_freezePartialTokens_RevertWhen_TheTotalFrozenExceedsTheBalance(
        uint256 _alreadyFrozen,
        uint256 _excess
    ) public {
        uint256 alreadyFrozen = bound(_alreadyFrozen, 0, ALICE_INITIAL_BALANCE);
        uint256 excess = bound(_excess, 1, MAX_AMOUNT);
        _mintAndFreeze(aliceWallet, 0, alreadyFrozen);

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Amount exceeds available balance"));
        token.freezePartialTokens(aliceWallet, ALICE_INITIAL_BALANCE - alreadyFrozen + excess);
    }

    function testFuzz_unfreezePartialTokens_RevertWhen_AmountExceedsTheFrozenTokens(uint256 _frozen, uint256 _excess)
        public
    {
        uint256 frozen = bound(_frozen, 0, ALICE_INITIAL_BALANCE);
        uint256 excess = bound(_excess, 1, MAX_AMOUNT);
        _mintAndFreeze(aliceWallet, 0, frozen);

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Amount should be less than or equal to frozen tokens"));
        token.unfreezePartialTokens(aliceWallet, frozen + excess);
    }

    // ----- forcedTransfer -----

    function testFuzz_forcedTransfer_UnfreezesExactlyTheShortfall(uint256 _frozen, uint256 _amount) public {
        uint256 frozen = bound(_frozen, 0, ALICE_INITIAL_BALANCE);
        uint256 amount = bound(_amount, 0, ALICE_INITIAL_BALANCE);
        _mintAndFreeze(aliceWallet, 0, frozen);

        vm.prank(tokenAgent);
        token.forcedTransfer(aliceWallet, bobWallet, amount);

        // Moving more than the free balance unfreezes the shortfall first.
        uint256 shortfall = _shortfall(amount, ALICE_INITIAL_BALANCE - frozen);
        assertEq(token.getFrozenTokens(aliceWallet), frozen - shortfall, "frozen tokens after the forced transfer");
        assertEq(token.balanceOf(aliceWallet), ALICE_INITIAL_BALANCE - amount, "sender balance");
        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE + amount, "recipient balance");
        assertLe(token.getFrozenTokens(aliceWallet), token.balanceOf(aliceWallet), "frozen tokens <= balance");
    }

    // ----- recoveryAddress -----

    /// @dev The new wallet receives the whole balance, the same frozen tokens, and the frozen flag of the lost one.
    function testFuzz_recoveryAddress_MovesTheBalanceAndTheFreezeState(uint256 _frozen, bool _walletFrozen) public {
        uint256 frozen = bound(_frozen, 0, BOB_INITIAL_BALANCE);
        address newWallet = makeAddr("bobNewWallet");
        vm.prank(bobWallet);
        bobIdentity.addKey(_keyHash(newWallet), MANAGEMENT_KEY, ECDSA_KEY_TYPE);
        vm.startPrank(tokenAgent);
        token.freezePartialTokens(bobWallet, frozen);
        token.setAddressFrozen(bobWallet, _walletFrozen);

        token.recoveryAddress(bobWallet, newWallet, address(bobIdentity));
        vm.stopPrank();

        assertEq(token.balanceOf(newWallet), BOB_INITIAL_BALANCE, "balance of the new wallet");
        assertEq(token.balanceOf(bobWallet), 0, "balance of the lost wallet");
        assertEq(token.getFrozenTokens(newWallet), frozen, "frozen tokens of the new wallet");
        assertEq(token.isFrozen(newWallet), _walletFrozen, "frozen flag of the new wallet");
        assertEq(address(identityRegistry.identity(newWallet)), address(bobIdentity), "identity of the new wallet");
        assertFalse(identityRegistry.contains(bobWallet), "the lost wallet should be unregistered");
    }

    // ----- Helpers -----

    /// @dev Mints `_minted` tokens to `_wallet`, then freezes `_frozen` of its tokens.
    function _mintAndFreeze(address _wallet, uint256 _minted, uint256 _frozen) private {
        vm.startPrank(tokenAgent);
        token.mint(_wallet, _minted);
        token.freezePartialTokens(_wallet, _frozen);
        vm.stopPrank();
    }

    /// @dev The smaller of the two values.
    function _min(uint256 _first, uint256 _second) private pure returns (uint256) {
        return _first < _second ? _first : _second;
    }

    /// @dev How much of `_amount` the free balance `_freeBalance` cannot cover: 0 when it covers it all.
    function _shortfall(uint256 _amount, uint256 _freeBalance) private pure returns (uint256) {
        if (_amount <= _freeBalance) {
            return 0;
        }
        return _amount - _freeBalance;
    }

}
