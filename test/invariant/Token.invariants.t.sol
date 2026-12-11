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

import { StdInvariant } from "@forge-std/StdInvariant.sol";
import { console } from "@forge-std/console.sol";

import { ModularCompliance } from "contracts/compliance/modular/ModularCompliance.sol";
import { TestModule } from "contracts/compliance/modular/modules/TestModule.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";
import { TokenHandler } from "test/invariant/handlers/TokenHandler.sol";

/// @title TokenInvariants
/// @notice Checks eleven properties of the token that must hold after any sequence of mints, burns, transfers, freezes,
///  pauses, registrations and recoveries.
/// @dev How an invariant test runs: Forge calls the functions of TokenHandler in random order with random arguments
///  (256 runs of 64 calls, see foundry.toml) and, after each call, checks every `invariant_` function below. The
///  handler records what happened in "ghost" variables and raises a leak flag when an action succeeded that should
///  have been refused.
///
///  Starts from the suite of {TREXSuiteTest}, with a ModularCompliance whose single TestModule the handler switches
///  between allowing and refusing every transfer. The token holders are Alice and Bob (verified), Bob's recovery
///  wallet (a management key of his identity, verified only after a recovery) and Charlie (a valid claim, registered
///  and unregistered by the handler).
///
///  Invariants:
///   INV-1  totalSupply == initial supply + ghost minted - ghost burned      (supply moves only by mint and burn)
///   INV-2  sum of balanceOf(holder) == totalSupply                           (nobody else holds tokens)
///   INV-3  getFrozenTokens(holder) <= balanceOf(holder)                      (the free balance is never negative)
///   INV-4  no holder transfer succeeded while the token was paused
///   INV-5  no holder transfer succeeded from or to a frozen wallet
///   INV-6  no holder transfer spent frozen tokens
///   INV-7  no transfer, forced transfer or mint landed on an unverified wallet
///   INV-8  no holder transfer or mint succeeded while the compliance refused it
///   INV-9  every transfer moved exactly its amount, and transferFrom spent exactly that much allowance
///   INV-10 the compliance stays bound to the token
///   INV-11 recovery keeps Bob's identity on exactly one wallet and leaves nothing on the other
contract TokenInvariants is StdInvariant, TREXSuiteTest {

    TokenHandler internal handler;

    /// @dev The token's compliance, with one TestModule that the handler switches on and off.
    ModularCompliance internal compliance;

    /// @dev A second wallet of Bob's, already a management key of his identity: recoveries move him between the two.
    address internal bobRecoveryWallet = makeAddr("bobRecoveryWallet");

    function setUp() public override {
        super.setUp();
        TestModule blockingModule = _giveTheTokenASwitchableCompliance();
        _prepareCharlieAndBobsRecoveryWallet();
        handler = _deployHandler(blockingModule);
        _targetTheHandler();
    }

    // ----- Invariants -----

    /// INV-1
    function invariant_supplyMovesOnlyByMintAndBurn() public view {
        uint256 initialSupply = ALICE_INITIAL_BALANCE + BOB_INITIAL_BALANCE;
        assertEq(
            token.totalSupply(), initialSupply + handler.ghostMinted() - handler.ghostBurned(), "INV-1 supply drift"
        );
    }

    /// INV-2
    function invariant_holdersHoldTheWholeSupply() public view {
        uint256 sumOfBalances;
        for (uint256 i = 0; i < handler.actorCount(); ++i) {
            sumOfBalances += token.balanceOf(handler.actorAt(i));
        }
        assertEq(sumOfBalances, token.totalSupply(), "INV-2 balances do not sum to the supply");
    }

    /// INV-3
    function invariant_frozenTokensNeverExceedTheBalance() public view {
        for (uint256 i = 0; i < handler.actorCount(); ++i) {
            address holder = handler.actorAt(i);
            assertLe(token.getFrozenTokens(holder), token.balanceOf(holder), "INV-3 frozen tokens above the balance");
        }
    }

    /// INV-4
    function invariant_pauseBlocksHolderTransfers() public view {
        assertFalse(handler.pausedTransferLeak(), "INV-4 a transfer succeeded while paused");
    }

    /// INV-5
    function invariant_frozenWalletsCannotTransfer() public view {
        assertFalse(handler.frozenWalletLeak(), "INV-5 a transfer succeeded from or to a frozen wallet");
    }

    /// INV-6
    function invariant_holdersCannotSpendFrozenTokens() public view {
        assertFalse(handler.frozenTokensLeak(), "INV-6 a transfer spent frozen tokens");
    }

    /// INV-7
    function invariant_onlyVerifiedWalletsReceive() public view {
        assertFalse(handler.unverifiedRecipientLeak(), "INV-7 tokens landed on an unverified wallet");
    }

    /// INV-8
    function invariant_complianceGatesTransfersAndMints() public view {
        assertFalse(handler.complianceLeak(), "INV-8 a transfer or a mint passed a refusing compliance");
    }

    /// INV-9
    function invariant_transfersMoveExactlyTheirAmount() public view {
        assertFalse(handler.balanceAccountingLeak(), "INV-9 a transfer moved another amount");
        assertFalse(handler.allowanceAccountingLeak(), "INV-9 transferFrom spent another allowance");
    }

    /// INV-10
    function invariant_complianceStaysBoundToTheToken() public view {
        assertEq(compliance.getTokenBound(), address(token), "INV-10 compliance unbound");
        assertEq(address(token.compliance()), address(compliance), "INV-10 token compliance changed");
    }

    /// INV-11
    function invariant_recoveryKeepsBobOnExactlyOneWallet() public view {
        bool onBobWallet = identityRegistry.contains(bobWallet);
        bool onRecoveryWallet = identityRegistry.contains(bobRecoveryWallet);
        assertTrue(onBobWallet != onRecoveryWallet, "INV-11 Bob's identity on both or neither wallet");
        address formerWallet = onBobWallet ? bobRecoveryWallet : bobWallet;
        assertEq(token.balanceOf(formerWallet), 0, "INV-11 tokens left on the recovered wallet");
    }

    /// @notice How often each transition fired (visible with `forge test -vv`).
    function invariant_callSummary() public view {
        console.log("mint                 ", handler.callsMint());
        console.log("burn                 ", handler.callsBurn());
        console.log("transfer             ", handler.callsTransfer());
        console.log("transferFrom         ", handler.callsTransferFrom());
        console.log("successful transfers ", handler.successfulTransfers());
        console.log("forcedTransfer       ", handler.callsForcedTransfer());
        console.log("freeze               ", handler.callsFreeze());
        console.log("unfreeze             ", handler.callsUnfreeze());
        console.log("setAddressFrozen     ", handler.callsSetAddressFrozen());
        console.log("setPaused            ", handler.callsSetPaused());
        console.log("compliance switch    ", handler.callsSetComplianceBlocking());
        console.log("charlie registration ", handler.callsToggleCharlie());
        console.log("recoverBob           ", handler.callsRecoverBob());
    }

    // ----- Setup steps -----

    /// @dev Gives the token a ModularCompliance with one TestModule, which allows every transfer until the handler
    ///  switches it, and returns the module.
    function _giveTheTokenASwitchableCompliance() private returns (TestModule blockingModule) {
        compliance = _deployModularComplianceProxy();
        blockingModule = _deployTestModule();
        vm.startPrank(deployer);
        compliance.addModule(address(blockingModule));
        token.setCompliance(address(compliance));
        vm.stopPrank();
    }

    /// @dev Charlie gets a valid claim but stays unregistered; Bob's recovery wallet becomes a management key of his
    ///  identity, which makes it a valid recovery wallet.
    function _prepareCharlieAndBobsRecoveryWallet() private {
        _addSignedClaim(charlieIdentity, charlieWallet);
        vm.prank(bobWallet);
        bobIdentity.addKey(_keyHash(bobRecoveryWallet), MANAGEMENT_KEY, ECDSA_KEY_TYPE);
    }

    /// @dev Deploys the handler over the suite's accounts, with Alice, Bob, Charlie and Bob's recovery wallet as the
    ///  token holders, and `anotherWallet` as the spender of `transferFrom`.
    function _deployHandler(TestModule _blockingModule) private returns (TokenHandler newHandler) {
        address[] memory actors = new address[](4);
        actors[0] = aliceWallet;
        actors[1] = bobWallet;
        actors[2] = charlieWallet;
        actors[3] = bobRecoveryWallet;
        newHandler = new TokenHandler(
            token,
            _blockingModule,
            tokenAgent,
            deployer,
            anotherWallet,
            actors,
            charlieWallet,
            charlieIdentity,
            bobWallet,
            bobRecoveryWallet,
            bobIdentity
        );
    }

    /// @dev Tells Forge to call only the handler's actions. A selector listed twice is picked twice as often: holder
    ///  transfers come up twice as often as each agent action.
    function _targetTheHandler() private {
        targetContract(address(handler));
        bytes4[] memory selectors = new bytes4[](14);
        selectors[0] = TokenHandler.mint.selector;
        selectors[1] = TokenHandler.burn.selector;
        selectors[2] = TokenHandler.forcedTransfer.selector;
        selectors[3] = TokenHandler.freezePartialTokens.selector;
        selectors[4] = TokenHandler.unfreezePartialTokens.selector;
        selectors[5] = TokenHandler.setAddressFrozen.selector;
        selectors[6] = TokenHandler.setPaused.selector;
        selectors[7] = TokenHandler.toggleCharlieRegistration.selector;
        selectors[8] = TokenHandler.recoverBob.selector;
        selectors[9] = TokenHandler.setComplianceBlocking.selector;
        selectors[10] = TokenHandler.transfer.selector;
        selectors[11] = TokenHandler.transferFrom.selector;
        selectors[12] = TokenHandler.transfer.selector;
        selectors[13] = TokenHandler.transferFrom.selector;
        targetSelector(FuzzSelector({ addr: address(handler), selectors: selectors }));
    }

}
