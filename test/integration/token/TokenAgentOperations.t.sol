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

/// @title TokenAgentOperationsTest
/// @notice Tests the supply operations reserved to the token's agents: mint, burn and forced transfer.
/// @dev Starts from the suite of {TREXSuiteTest}: `tokenAgent` is agent of the token, Alice and Bob are verified,
///  Alice holds ALICE_INITIAL_BALANCE tokens and Bob BOB_INITIAL_BALANCE. `anotherWallet` is not verified.
///
///  Unlike investor transfers, a forced transfer ignores the pause, the frozen flags and the compliance rules; it
///  still requires a verified recipient. A burn or a forced transfer larger than the free balance (balance minus frozen
///  tokens) first unfreezes the missing part.
contract TokenAgentOperationsTest is TREXSuiteTest {

    /// @dev The amount most tests move. Any amount below the balances works.
    uint256 internal constant AMOUNT = 100;

    /// @dev Copies of the events of IERC20 and IToken that the tests expect. Solidity 0.8.17 cannot emit an event
    ///  declared in another contract (`emit IERC20.Event` needs 0.8.21), so `vm.expectEmit` is given these.
    event Transfer(address indexed from, address indexed to, uint256 value);
    event TokensUnfrozen(address indexed _userAddress, uint256 _amount);

    // ----- forcedTransfer -----

    function test_forcedTransfer_MovesTheTokens_WhenTheTransferBreaksComplianceRules() public {
        _bindBlockingCompliance();

        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, bobWallet, AMOUNT);
        vm.prank(tokenAgent);
        token.forcedTransfer(aliceWallet, bobWallet, AMOUNT);

        assertEq(token.balanceOf(bobWallet), BOB_INITIAL_BALANCE + AMOUNT, "balance of bob");
    }

    function test_forcedTransfer_UnfreezesTokens_WhenTheAmountExceedsTheFreeBalance() public {
        // Alice holds 1000 tokens: 900 frozen, 100 free.
        assertEq(token.balanceOf(aliceWallet), 1000, "alice should start with 1000 tokens");
        vm.prank(tokenAgent);
        token.freezePartialTokens(aliceWallet, 900);

        // Moving 950 tokens needs 850 more than the free 100, so 850 tokens are unfrozen and 50 stay frozen.
        vm.expectEmit(address(token));
        emit TokensUnfrozen(aliceWallet, 850);
        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, bobWallet, 950);
        vm.prank(tokenAgent);
        token.forcedTransfer(aliceWallet, bobWallet, 950);

        assertEq(token.getFrozenTokens(aliceWallet), 50, "frozen tokens left");
        assertEq(token.balanceOf(aliceWallet), 50, "balance of alice");
    }

    function test_forcedTransfer_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(aliceWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.forcedTransfer(aliceWallet, bobWallet, AMOUNT);
    }

    function test_forcedTransfer_RevertWhen_SourceBalanceIsTooLow() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("sender balance too low"));
        token.forcedTransfer(aliceWallet, bobWallet, ALICE_INITIAL_BALANCE + 1);
    }

    function test_forcedTransfer_RevertWhen_RecipientIsNotVerified() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Transfer not possible"));
        token.forcedTransfer(aliceWallet, anotherWallet, AMOUNT);
    }

    // ----- mint -----

    function test_mint_CreatesTokensForTheRecipient() public {
        vm.expectEmit(address(token));
        emit Transfer(address(0), aliceWallet, AMOUNT);
        vm.prank(tokenAgent);
        token.mint(aliceWallet, AMOUNT);

        assertEq(token.balanceOf(aliceWallet), ALICE_INITIAL_BALANCE + AMOUNT, "balance of alice");
        assertEq(token.totalSupply(), ALICE_INITIAL_BALANCE + BOB_INITIAL_BALANCE + AMOUNT, "total supply");
    }

    function test_mint_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(aliceWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.mint(aliceWallet, AMOUNT);
    }

    function test_mint_RevertWhen_RecipientIsNotVerified() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Identity is not verified."));
        token.mint(anotherWallet, AMOUNT);
    }

    function test_mint_RevertWhen_MintBreaksComplianceRules() public {
        _bindBlockingCompliance();

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Compliance not followed"));
        token.mint(aliceWallet, AMOUNT);
    }

    // ----- burn -----

    function test_burn_DestroysTokensOfTheHolder() public {
        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, address(0), AMOUNT);
        vm.prank(tokenAgent);
        token.burn(aliceWallet, AMOUNT);

        assertEq(token.balanceOf(aliceWallet), ALICE_INITIAL_BALANCE - AMOUNT, "balance of alice");
        assertEq(token.totalSupply(), ALICE_INITIAL_BALANCE + BOB_INITIAL_BALANCE - AMOUNT, "total supply");
    }

    function test_burn_UnfreezesTokens_WhenTheAmountExceedsTheFreeBalance() public {
        // Alice holds 1000 tokens: 900 frozen, 100 free.
        assertEq(token.balanceOf(aliceWallet), 1000, "alice should start with 1000 tokens");
        vm.prank(tokenAgent);
        token.freezePartialTokens(aliceWallet, 900);

        // Burning 950 tokens needs 850 more than the free 100, so 850 tokens are unfrozen and 50 stay frozen.
        vm.expectEmit(address(token));
        emit TokensUnfrozen(aliceWallet, 850);
        vm.expectEmit(address(token));
        emit Transfer(aliceWallet, address(0), 950);
        vm.prank(tokenAgent);
        token.burn(aliceWallet, 950);

        assertEq(token.getFrozenTokens(aliceWallet), 50, "frozen tokens left");
        assertEq(token.balanceOf(aliceWallet), 50, "balance of alice");
    }

    function test_burn_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(aliceWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.burn(aliceWallet, AMOUNT);
    }

    function test_burn_RevertWhen_SourceBalanceIsTooLow() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("cannot burn more than balance"));
        token.burn(aliceWallet, ALICE_INITIAL_BALANCE + 1);
    }

    // ----- Helpers -----


}
