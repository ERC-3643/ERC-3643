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

import { ModularCompliance } from "contracts/compliance/modular/ModularCompliance.sol";
import { TestModule } from "contracts/compliance/modular/modules/TestModule.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

contract TokenTransferTest is TREXSuiteTest {

    /// @dev Mirror IERC20 and IToken: solc 0.8.17 cannot emit an event through its interface name.
    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);
    event TokensUnfrozen(address indexed _userAddress, uint256 _amount);

    // ----- approve -----

    function test_approve_SetsTheAllowance() public {
        vm.expectEmit(address(token));
        emit Approval(aliceWallet, anotherWallet, 100);
        vm.prank(aliceWallet);
        token.approve(anotherWallet, 100);

        assertEq(token.allowance(aliceWallet, anotherWallet), 100, "allowance");
    }

    // ----- increaseAllowance -----

    function test_increaseAllowance_IncreasesTheAllowance() public {
        vm.startPrank(aliceWallet);
        token.approve(anotherWallet, 100);

        vm.expectEmit(address(token));
        emit Approval(aliceWallet, anotherWallet, 200);
        token.increaseAllowance(anotherWallet, 100);
        vm.stopPrank();

        assertEq(token.allowance(aliceWallet, anotherWallet), 200, "allowance");
    }

    // ----- decreaseAllowance -----

    function test_decreaseAllowance_DecreasesTheAllowance() public {
        vm.startPrank(aliceWallet);
        token.approve(anotherWallet, 150);

        vm.expectEmit(address(token));
        emit Approval(aliceWallet, anotherWallet, 50);
        token.decreaseAllowance(anotherWallet, 100);
        vm.stopPrank();

        assertEq(token.allowance(aliceWallet, anotherWallet), 50, "allowance");
    }

    // ----- transfer -----

    function test_transfer_RevertWhen_TokenIsPaused() public {
        vm.prank(tokenAgent);
        token.pause();

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Pausable: paused"));
        token.transfer(bobWallet, 100);
    }

    function test_transfer_RevertWhen_RecipientIsFrozen() public {
        vm.prank(tokenAgent);
        token.setAddressFrozen(bobWallet, true);

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("wallet is frozen"));
        token.transfer(bobWallet, 100);
    }

    function test_transfer_RevertWhen_SenderIsFrozen() public {
        vm.prank(tokenAgent);
        token.setAddressFrozen(aliceWallet, true);

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("wallet is frozen"));
        token.transfer(bobWallet, 100);
    }

    function test_transfer_RevertWhen_SenderBalanceIsTooLow() public {
        uint256 balance = token.balanceOf(aliceWallet);

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Insufficient Balance"));
        token.transfer(bobWallet, balance + 1000);
    }

    function test_transfer_RevertWhen_SenderUnfrozenBalanceIsTooLow() public {
        uint256 balance = token.balanceOf(aliceWallet);
        vm.prank(tokenAgent);
        token.freezePartialTokens(aliceWallet, balance - 100);

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Insufficient Balance"));
        token.transfer(bobWallet, balance);
    }

    function test_transfer_RevertWhen_RecipientIsNotVerified() public {
        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Transfer not possible"));
        token.transfer(anotherWallet, 100);
    }

    function test_transfer_RevertWhen_TransferBreaksComplianceRules() public {
        _bindBlockingCompliance();

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Transfer not possible"));
        token.transfer(bobWallet, 100);
    }

    function test_transfer_TransfersTheTokens() public {
        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, bobWallet, 100);
        vm.prank(aliceWallet);
        token.transfer(bobWallet, 100);
    }

    // ----- batchTransfer -----

    function test_batchTransfer_TransfersTheTokens() public {
        address[] memory recipients = new address[](2);
        recipients[0] = bobWallet;
        recipients[1] = bobWallet;

        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, bobWallet, 100);
        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, bobWallet, 200);
        vm.prank(aliceWallet);
        token.batchTransfer(recipients, _uintArray(100, 200));
    }

    // ----- transferFrom -----

    function test_transferFrom_RevertWhen_TokenIsPaused() public {
        vm.prank(tokenAgent);
        token.pause();

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Pausable: paused"));
        token.transferFrom(aliceWallet, bobWallet, 100);
    }

    function test_transferFrom_RevertWhen_SenderIsFrozen() public {
        vm.prank(tokenAgent);
        token.setAddressFrozen(aliceWallet, true);

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("wallet is frozen"));
        token.transferFrom(aliceWallet, bobWallet, 100);
    }

    function test_transferFrom_RevertWhen_RecipientIsFrozen() public {
        vm.prank(tokenAgent);
        token.setAddressFrozen(bobWallet, true);

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("wallet is frozen"));
        token.transferFrom(aliceWallet, bobWallet, 100);
    }

    function test_transferFrom_RevertWhen_SenderBalanceIsTooLow() public {
        uint256 balance = token.balanceOf(aliceWallet);

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Insufficient Balance"));
        token.transferFrom(aliceWallet, bobWallet, balance + 1000);
    }

    function test_transferFrom_RevertWhen_SenderUnfrozenBalanceIsTooLow() public {
        uint256 balance = token.balanceOf(aliceWallet);
        vm.prank(tokenAgent);
        token.freezePartialTokens(aliceWallet, balance - 100);

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Insufficient Balance"));
        token.transferFrom(aliceWallet, bobWallet, balance);
    }

    function test_transferFrom_RevertWhen_RecipientIsNotVerified() public {
        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Transfer not possible"));
        token.transferFrom(aliceWallet, anotherWallet, 100);
    }

    function test_transferFrom_RevertWhen_TransferBreaksComplianceRules() public {
        _bindBlockingCompliance();

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Transfer not possible"));
        token.transferFrom(aliceWallet, bobWallet, 100);
    }

    function test_transferFrom_TransfersTheTokensAndSpendsTheAllowance() public {
        vm.prank(aliceWallet);
        token.approve(anotherWallet, 100);

        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, bobWallet, 100);
        vm.prank(anotherWallet);
        token.transferFrom(aliceWallet, bobWallet, 100);

        assertEq(token.allowance(aliceWallet, anotherWallet), 0, "allowance");
    }

    // ----- forcedTransfer -----

    function test_forcedTransfer_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(aliceWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.forcedTransfer(aliceWallet, bobWallet, 100);
    }

    function test_forcedTransfer_RevertWhen_SourceBalanceIsTooLow() public {
        uint256 balance = token.balanceOf(aliceWallet);

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("sender balance too low"));
        token.forcedTransfer(aliceWallet, bobWallet, balance + 1000);
    }

    function test_forcedTransfer_RevertWhen_RecipientIsNotVerified() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Transfer not possible"));
        token.forcedTransfer(aliceWallet, anotherWallet, 100);
    }

    function test_forcedTransfer_TransfersTheTokens_WhenTransferBreaksComplianceRules() public {
        _bindBlockingCompliance();

        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, bobWallet, 100);
        vm.prank(tokenAgent);
        token.forcedTransfer(aliceWallet, bobWallet, 100);
    }

    function test_forcedTransfer_UnfreezesTokens_WhenAmountExceedsTheUnfrozenBalance() public {
        uint256 balance = token.balanceOf(aliceWallet);
        vm.prank(tokenAgent);
        token.freezePartialTokens(aliceWallet, balance - 100);

        vm.expectEmit(address(token));
        emit TokensUnfrozen(aliceWallet, balance - 150);
        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, bobWallet, balance - 50);
        vm.prank(tokenAgent);
        token.forcedTransfer(aliceWallet, bobWallet, balance - 50);

        assertEq(token.getFrozenTokens(aliceWallet), 50, "frozen tokens");
    }

    // ----- mint -----

    function test_mint_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(aliceWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.mint(aliceWallet, 100);
    }

    function test_mint_RevertWhen_RecipientIsNotVerified() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Identity is not verified."));
        token.mint(anotherWallet, 100);
    }

    function test_mint_RevertWhen_MintBreaksComplianceRules() public {
        _bindBlockingCompliance();

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Compliance not followed"));
        token.mint(aliceWallet, 100);
    }

    // ----- burn -----

    function test_burn_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(aliceWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.burn(aliceWallet, 100);
    }

    function test_burn_RevertWhen_SourceBalanceIsTooLow() public {
        uint256 balance = token.balanceOf(aliceWallet);

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("cannot burn more than balance"));
        token.burn(aliceWallet, balance + 1000);
    }

    function test_burn_BurnsAndUnfreezesTokens_WhenAmountExceedsTheUnfrozenBalance() public {
        uint256 balance = token.balanceOf(aliceWallet);
        vm.prank(tokenAgent);
        token.freezePartialTokens(aliceWallet, balance - 100);

        vm.expectEmit(address(token));
        emit TokensUnfrozen(aliceWallet, balance - 150);
        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, address(0), balance - 50);
        vm.prank(tokenAgent);
        token.burn(aliceWallet, balance - 50);

        assertEq(token.getFrozenTokens(aliceWallet), 50, "frozen tokens");
    }

    // ----- Helpers -----

    /// @dev Gives the token a ModularCompliance whose only module refuses every transfer and every mint.
    function _bindBlockingCompliance() private {
        ModularCompliance compliance = _deployModularComplianceProxy();
        TestModule module = _deployTestModule();

        vm.startPrank(deployer);
        compliance.addModule(address(module));
        token.setCompliance(address(compliance));
        compliance.callModuleFunction(abi.encodeCall(TestModule.blockModule, (true)), address(module));
        vm.stopPrank();
    }

}
