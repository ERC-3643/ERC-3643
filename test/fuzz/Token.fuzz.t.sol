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

/// @title Token property fuzzing
/// @notice Stateless properties of the token's balance, allowance and freeze arithmetic, on the suite of
///         TREXSuiteTest: Alice and Bob are verified, Alice holds 1000 tokens and Bob 500, the token is unpaused.
contract TokenFuzzTest is TREXSuiteTest {

    /// @dev Upper bound of the fuzzed amounts: large enough for any real supply, far from overflowing a sum.
    uint256 internal constant MAX_AMOUNT = 1e30;

    // ----- mint / burn -----

    function testFuzz_mint_IncreasesTheSupplyAndTheBalanceByTheAmount(uint256 _amount) public {
        _amount = bound(_amount, 0, MAX_AMOUNT);
        uint256 supplyBefore = token.totalSupply();
        uint256 balanceBefore = token.balanceOf(aliceWallet);

        vm.prank(tokenAgent);
        token.mint(aliceWallet, _amount);

        assertEq(token.totalSupply(), supplyBefore + _amount, "supply");
        assertEq(token.balanceOf(aliceWallet), balanceBefore + _amount, "balance");
    }

    function testFuzz_burn_UnfreezesExactlyTheShortfall(uint256 _minted, uint256 _frozen, uint256 _burned) public {
        _minted = bound(_minted, 0, MAX_AMOUNT);
        uint256 balance = ALICE_INITIAL_BALANCE + _minted;
        _frozen = bound(_frozen, 0, balance);
        _burned = bound(_burned, 0, balance);
        uint256 supplyBefore = token.totalSupply() + _minted;
        _mintAndFreeze(aliceWallet, _minted, _frozen);

        vm.prank(tokenAgent);
        token.burn(aliceWallet, _burned);

        uint256 freeBalance = balance - _frozen;
        uint256 expectedFrozen = _burned > freeBalance ? _frozen - (_burned - freeBalance) : _frozen;
        assertEq(token.getFrozenTokens(aliceWallet), expectedFrozen, "frozen tokens after the burn");
        assertEq(token.balanceOf(aliceWallet), balance - _burned, "balance after the burn");
        assertEq(token.totalSupply(), supplyBefore - _burned, "supply after the burn");
    }

    function testFuzz_burn_RevertWhen_AmountExceedsTheBalance(uint256 _excess) public {
        _excess = bound(_excess, 1, MAX_AMOUNT);

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("cannot burn more than balance"));
        token.burn(aliceWallet, ALICE_INITIAL_BALANCE + _excess);
    }

    // ----- transfer -----

    function testFuzz_transfer_MovesExactlyTheAmountAndKeepsTheSupply(uint256 _amount) public {
        _amount = bound(_amount, 0, ALICE_INITIAL_BALANCE);
        uint256 supplyBefore = token.totalSupply();

        vm.prank(aliceWallet);
        assertTrue(token.transfer(bobWallet, _amount), "transfer should return true");

        assertEq(token.balanceOf(aliceWallet), ALICE_INITIAL_BALANCE - _amount, "sender balance");
        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE + _amount, "recipient balance");
        assertEq(token.totalSupply(), supplyBefore, "supply");
    }

    function testFuzz_transfer_RevertWhen_AmountExceedsTheFreeBalance(uint256 _frozen, uint256 _amount) public {
        _frozen = bound(_frozen, 0, ALICE_INITIAL_BALANCE);
        uint256 freeBalance = ALICE_INITIAL_BALANCE - _frozen;
        _amount = bound(_amount, freeBalance + 1, MAX_AMOUNT);
        _mintAndFreeze(aliceWallet, 0, _frozen);

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Insufficient Balance"));
        token.transfer(bobWallet, _amount);
    }

    function testFuzz_batchTransfer_MovesTheSumOfTheAmounts(uint256 _first, uint256 _second) public {
        _first = bound(_first, 0, ALICE_INITIAL_BALANCE);
        _second = bound(_second, 0, ALICE_INITIAL_BALANCE - _first);
        address[] memory recipients = new address[](2);
        recipients[0] = bobWallet;
        recipients[1] = bobWallet;

        vm.prank(aliceWallet);
        token.batchTransfer(recipients, _uintArray(_first, _second));

        assertEq(token.balanceOf(aliceWallet), ALICE_INITIAL_BALANCE - _first - _second, "sender balance");
        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE + _first + _second, "recipient balance");
    }

    // ----- allowances -----

    function testFuzz_transferFrom_SpendsExactlyTheAmountFromTheAllowance(uint256 _allowance, uint256 _amount) public {
        _allowance = bound(_allowance, 0, MAX_AMOUNT);
        _amount = bound(_amount, 0, _min(_allowance, ALICE_INITIAL_BALANCE));
        vm.prank(aliceWallet);
        token.approve(anotherWallet, _allowance);

        vm.prank(anotherWallet);
        token.transferFrom(aliceWallet, bobWallet, _amount);

        assertEq(token.allowance(aliceWallet, anotherWallet), _allowance - _amount, "allowance left");
        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE + _amount, "recipient balance");
    }

    function testFuzz_transferFrom_RevertWhen_AmountExceedsTheAllowance(uint256 _allowance, uint256 _amount) public {
        _allowance = bound(_allowance, 0, ALICE_INITIAL_BALANCE - 1);
        _amount = bound(_amount, _allowance + 1, ALICE_INITIAL_BALANCE);
        vm.prank(aliceWallet);
        token.approve(anotherWallet, _allowance);

        vm.prank(anotherWallet);
        vm.expectRevert(stdError.arithmeticError);
        token.transferFrom(aliceWallet, bobWallet, _amount);
    }

    function testFuzz_increaseAllowance_AddsToTheAllowance(uint256 _initial, uint256 _added) public {
        _initial = bound(_initial, 0, MAX_AMOUNT);
        _added = bound(_added, 0, MAX_AMOUNT);
        vm.startPrank(aliceWallet);
        token.approve(anotherWallet, _initial);
        token.increaseAllowance(anotherWallet, _added);
        vm.stopPrank();

        assertEq(token.allowance(aliceWallet, anotherWallet), _initial + _added, "allowance");
    }

    function testFuzz_decreaseAllowance_SubtractsFromTheAllowance(uint256 _initial, uint256 _subtracted) public {
        _initial = bound(_initial, 0, MAX_AMOUNT);
        _subtracted = bound(_subtracted, 0, _initial);
        vm.startPrank(aliceWallet);
        token.approve(anotherWallet, _initial);
        token.decreaseAllowance(anotherWallet, _subtracted);
        vm.stopPrank();

        assertEq(token.allowance(aliceWallet, anotherWallet), _initial - _subtracted, "allowance");
    }

    function testFuzz_decreaseAllowance_RevertWhen_BelowZero(uint256 _initial, uint256 _subtracted) public {
        _initial = bound(_initial, 0, MAX_AMOUNT);
        _subtracted = bound(_subtracted, _initial + 1, MAX_AMOUNT + 1);
        vm.startPrank(aliceWallet);
        token.approve(anotherWallet, _initial);

        vm.expectRevert(stdError.arithmeticError);
        token.decreaseAllowance(anotherWallet, _subtracted);
        vm.stopPrank();
    }

    // ----- freeze / unfreeze -----

    function testFuzz_freezePartialTokens_NeverExceedsTheBalance(uint256 _minted, uint256 _frozen) public {
        _minted = bound(_minted, 0, MAX_AMOUNT);
        _frozen = bound(_frozen, 0, ALICE_INITIAL_BALANCE + _minted);

        _mintAndFreeze(aliceWallet, _minted, _frozen);

        assertEq(token.getFrozenTokens(aliceWallet), _frozen, "frozen tokens");
        assertLe(token.getFrozenTokens(aliceWallet), token.balanceOf(aliceWallet), "frozen tokens <= balance");
    }

    /// @dev Freezing in two steps is checked against the balance as a whole, not each step on its own.
    function testFuzz_freezePartialTokens_RevertWhen_TheTotalFrozenExceedsTheBalance(
        uint256 _alreadyFrozen,
        uint256 _excess
    ) public {
        _alreadyFrozen = bound(_alreadyFrozen, 0, ALICE_INITIAL_BALANCE);
        _excess = bound(_excess, 1, MAX_AMOUNT);
        _mintAndFreeze(aliceWallet, 0, _alreadyFrozen);

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Amount exceeds available balance"));
        token.freezePartialTokens(aliceWallet, ALICE_INITIAL_BALANCE - _alreadyFrozen + _excess);
    }

    function testFuzz_unfreezePartialTokens_ReleasesExactlyTheAmount(uint256 _frozen, uint256 _unfrozen) public {
        _frozen = bound(_frozen, 0, ALICE_INITIAL_BALANCE);
        _unfrozen = bound(_unfrozen, 0, _frozen);
        _mintAndFreeze(aliceWallet, 0, _frozen);

        vm.prank(tokenAgent);
        token.unfreezePartialTokens(aliceWallet, _unfrozen);

        assertEq(token.getFrozenTokens(aliceWallet), _frozen - _unfrozen, "frozen tokens");
    }

    function testFuzz_unfreezePartialTokens_RevertWhen_AmountExceedsTheFrozenTokens(uint256 _frozen, uint256 _excess)
        public
    {
        _frozen = bound(_frozen, 0, ALICE_INITIAL_BALANCE);
        _excess = bound(_excess, 1, MAX_AMOUNT);
        _mintAndFreeze(aliceWallet, 0, _frozen);

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Amount should be less than or equal to frozen tokens"));
        token.unfreezePartialTokens(aliceWallet, _frozen + _excess);
    }

    // ----- forcedTransfer -----

    function testFuzz_forcedTransfer_UnfreezesExactlyTheShortfall(uint256 _frozen, uint256 _amount) public {
        _frozen = bound(_frozen, 0, ALICE_INITIAL_BALANCE);
        _amount = bound(_amount, 0, ALICE_INITIAL_BALANCE);
        _mintAndFreeze(aliceWallet, 0, _frozen);

        vm.prank(tokenAgent);
        token.forcedTransfer(aliceWallet, bobWallet, _amount);

        uint256 freeBalance = ALICE_INITIAL_BALANCE - _frozen;
        uint256 expectedFrozen = _amount > freeBalance ? _frozen - (_amount - freeBalance) : _frozen;
        assertEq(token.getFrozenTokens(aliceWallet), expectedFrozen, "frozen tokens after the forced transfer");
        assertEq(token.balanceOf(aliceWallet), ALICE_INITIAL_BALANCE - _amount, "sender balance");
        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE + _amount, "recipient balance");
        assertLe(token.getFrozenTokens(aliceWallet), token.balanceOf(aliceWallet), "frozen tokens <= balance");
    }

    // ----- recoveryAddress -----

    /// @dev The new wallet receives the whole balance, the same frozen tokens, and the frozen flag of the lost one.
    function testFuzz_recoveryAddress_MovesTheBalanceAndTheFreezeState(uint256 _frozen, bool _walletFrozen) public {
        _frozen = bound(_frozen, 0, BOB_INITIAL_BALANCE);
        address newWallet = makeAddr("bobNewWallet");
        vm.prank(bobWallet);
        bobIdentity.addKey(_keyHash(newWallet), MANAGEMENT_KEY, ECDSA_KEY_TYPE);
        vm.startPrank(tokenAgent);
        token.freezePartialTokens(bobWallet, _frozen);
        token.setAddressFrozen(bobWallet, _walletFrozen);

        token.recoveryAddress(bobWallet, newWallet, address(bobIdentity));
        vm.stopPrank();

        assertEq(token.balanceOf(newWallet), BOB_INITIAL_BALANCE, "balance of the new wallet");
        assertEq(token.balanceOf(bobWallet), 0, "balance of the lost wallet");
        assertEq(token.getFrozenTokens(newWallet), _frozen, "frozen tokens of the new wallet");
        assertEq(token.isFrozen(newWallet), _walletFrozen, "frozen flag of the new wallet");
        assertEq(address(identityRegistry.identity(newWallet)), address(bobIdentity), "identity of the new wallet");
        assertFalse(identityRegistry.contains(bobWallet), "the lost wallet should be unregistered");
    }

    // ----- Helpers -----

    function _mintAndFreeze(address _wallet, uint256 _minted, uint256 _frozen) private {
        vm.startPrank(tokenAgent);
        token.mint(_wallet, _minted);
        token.freezePartialTokens(_wallet, _frozen);
        vm.stopPrank();
    }

    function _min(uint256 _first, uint256 _second) private pure returns (uint256) {
        return _first < _second ? _first : _second;
    }

}
