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

/// @title TokenTransferTest
/// @notice Tests the transfers investors make themselves, and the allowances behind `transferFrom`.
/// @dev Starts from the suite of {TREXSuiteTest}: the token is unpaused, Alice and Bob are verified, Alice holds
///  ALICE_INITIAL_BALANCE tokens and Bob BOB_INITIAL_BALANCE. `anotherWallet` is not verified, so it cannot receive
///  tokens; in the `transferFrom` tests it is the spender Alice approves.
///
///  A transfer goes through, in this order: the pause, the frozen flags of both wallets, the sender's free balance
///  (balance minus frozen tokens), the recipient's verification in the identity registry, and the compliance.
contract TokenTransferTest is TREXSuiteTest {

    /// @dev The amount most tests move. Any amount below the balances works.
    uint256 internal constant AMOUNT = 100;

    /// @dev Copies of the events of IERC20 that the tests expect. Solidity 0.8.17 cannot emit an event declared in
    ///  another contract (`emit IERC20.Event` needs 0.8.21), so `vm.expectEmit` is given these.
    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    // ----- approve -----

    function test_approve_SetsTheAllowance() public {
        vm.expectEmit(address(token));
        emit Approval(aliceWallet, anotherWallet, AMOUNT);
        vm.prank(aliceWallet);
        token.approve(anotherWallet, AMOUNT);

        assertEq(token.allowance(aliceWallet, anotherWallet), AMOUNT, "allowance");
    }

    // ----- increaseAllowance -----

    function test_increaseAllowance_AddsToTheAllowance() public {
        vm.startPrank(aliceWallet);
        token.approve(anotherWallet, 100);

        vm.expectEmit(address(token));
        emit Approval(aliceWallet, anotherWallet, 150);
        token.increaseAllowance(anotherWallet, 50);
        vm.stopPrank();

        assertEq(token.allowance(aliceWallet, anotherWallet), 150, "allowance");
    }

    // ----- decreaseAllowance -----

    function test_decreaseAllowance_SubtractsFromTheAllowance() public {
        vm.startPrank(aliceWallet);
        token.approve(anotherWallet, 150);

        vm.expectEmit(address(token));
        emit Approval(aliceWallet, anotherWallet, 50);
        token.decreaseAllowance(anotherWallet, 100);
        vm.stopPrank();

        assertEq(token.allowance(aliceWallet, anotherWallet), 50, "allowance");
    }

    // ----- transfer -----

    function test_transfer_MovesTheTokens() public {
        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, bobWallet, AMOUNT);
        vm.prank(aliceWallet);
        token.transfer(bobWallet, AMOUNT);

        assertEq(token.balanceOf(aliceWallet), ALICE_INITIAL_BALANCE - AMOUNT, "balance of alice");
        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE + AMOUNT, "balance of bob");
    }

    function test_transfer_RevertWhen_TokenIsPaused() public {
        vm.prank(tokenAgent);
        token.pause();

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Pausable: paused"));
        token.transfer(bobWallet, AMOUNT);
    }

    function test_transfer_RevertWhen_RecipientIsFrozen() public {
        vm.prank(tokenAgent);
        token.setAddressFrozen(bobWallet, true);

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("wallet is frozen"));
        token.transfer(bobWallet, AMOUNT);
    }

    function test_transfer_RevertWhen_SenderIsFrozen() public {
        vm.prank(tokenAgent);
        token.setAddressFrozen(aliceWallet, true);

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("wallet is frozen"));
        token.transfer(bobWallet, AMOUNT);
    }

    function test_transfer_RevertWhen_SenderBalanceIsTooLow() public {
        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Insufficient Balance"));
        token.transfer(bobWallet, ALICE_INITIAL_BALANCE + 1);
    }

    /// @dev Frozen tokens stay in the balance but cannot be transferred.
    function test_transfer_RevertWhen_SenderFreeBalanceIsTooLow() public {
        uint256 freeAmount = 100;
        _freezeAlicesTokensExcept(freeAmount);

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Insufficient Balance"));
        token.transfer(bobWallet, freeAmount + 1);
    }

    function test_transfer_RevertWhen_RecipientIsNotVerified() public {
        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Transfer not possible"));
        token.transfer(anotherWallet, AMOUNT);
    }

    function test_transfer_RevertWhen_TransferBreaksComplianceRules() public {
        _bindBlockingCompliance();

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Transfer not possible"));
        token.transfer(bobWallet, AMOUNT);
    }

    // ----- batchTransfer -----

    function test_batchTransfer_MakesEveryTransfer() public {
        address[] memory recipients = new address[](2);
        recipients[0] = bobWallet;
        recipients[1] = bobWallet;

        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, bobWallet, 100);
        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, bobWallet, 200);
        vm.prank(aliceWallet);
        token.batchTransfer(recipients, _uintArray(100, 200));

        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE + 300, "balance of bob");
    }

    // ----- transferFrom -----

    function test_transferFrom_MovesTheTokensAndSpendsTheAllowance() public {
        vm.prank(aliceWallet);
        token.approve(anotherWallet, AMOUNT);

        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, bobWallet, AMOUNT);
        vm.prank(anotherWallet);
        token.transferFrom(aliceWallet, bobWallet, AMOUNT);

        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE + AMOUNT, "balance of bob");
        assertEq(token.allowance(aliceWallet, anotherWallet), 0, "allowance");
    }

    /// @dev The allowance is checked last, by the subtraction that spends it, which underflows.
    function test_transferFrom_RevertWhen_AllowanceIsTooLow() public {
        vm.prank(aliceWallet);
        token.approve(anotherWallet, AMOUNT - 1);

        vm.prank(anotherWallet);
        vm.expectRevert(stdError.arithmeticError);
        token.transferFrom(aliceWallet, bobWallet, AMOUNT);
    }

    function test_transferFrom_RevertWhen_TokenIsPaused() public {
        _approveAnotherWalletForAllOfAlicesTokens();
        vm.prank(tokenAgent);
        token.pause();

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Pausable: paused"));
        token.transferFrom(aliceWallet, bobWallet, AMOUNT);
    }

    function test_transferFrom_RevertWhen_SenderIsFrozen() public {
        _approveAnotherWalletForAllOfAlicesTokens();
        vm.prank(tokenAgent);
        token.setAddressFrozen(aliceWallet, true);

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("wallet is frozen"));
        token.transferFrom(aliceWallet, bobWallet, AMOUNT);
    }

    function test_transferFrom_RevertWhen_RecipientIsFrozen() public {
        _approveAnotherWalletForAllOfAlicesTokens();
        vm.prank(tokenAgent);
        token.setAddressFrozen(bobWallet, true);

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("wallet is frozen"));
        token.transferFrom(aliceWallet, bobWallet, AMOUNT);
    }

    function test_transferFrom_RevertWhen_SenderBalanceIsTooLow() public {
        _approveAnotherWalletForAllOfAlicesTokens();

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Insufficient Balance"));
        token.transferFrom(aliceWallet, bobWallet, ALICE_INITIAL_BALANCE + 1);
    }

    function test_transferFrom_RevertWhen_SenderFreeBalanceIsTooLow() public {
        uint256 freeAmount = 100;
        _approveAnotherWalletForAllOfAlicesTokens();
        _freezeAlicesTokensExcept(freeAmount);

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Insufficient Balance"));
        token.transferFrom(aliceWallet, bobWallet, freeAmount + 1);
    }

    function test_transferFrom_RevertWhen_RecipientIsNotVerified() public {
        _approveAnotherWalletForAllOfAlicesTokens();

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Transfer not possible"));
        token.transferFrom(aliceWallet, charlieWallet, AMOUNT);
    }

    function test_transferFrom_RevertWhen_TransferBreaksComplianceRules() public {
        _approveAnotherWalletForAllOfAlicesTokens();
        _bindBlockingCompliance();

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Transfer not possible"));
        token.transferFrom(aliceWallet, bobWallet, AMOUNT);
    }

    // ----- Helpers -----

    /// @dev Alice lets `anotherWallet` spend all her tokens, so that the allowance is never what stops a transfer.
    function _approveAnotherWalletForAllOfAlicesTokens() private {
        vm.prank(aliceWallet);
        token.approve(anotherWallet, ALICE_INITIAL_BALANCE);
    }

    /// @dev Freezes all of Alice's tokens except `_freeAmount`, which stay free to transfer.
    function _freezeAlicesTokensExcept(uint256 _freeAmount) private {
        vm.prank(tokenAgent);
        token.freezePartialTokens(aliceWallet, ALICE_INITIAL_BALANCE - _freeAmount);
    }

}
