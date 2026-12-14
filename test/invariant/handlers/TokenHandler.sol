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

import { Test } from "@forge-std/Test.sol";
import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";

import { ModularCompliance } from "contracts/compliance/modular/ModularCompliance.sol";
import { TestModule } from "contracts/compliance/modular/modules/TestModule.sol";
import { IdentityRegistry } from "contracts/registry/implementation/IdentityRegistry.sol";
import { Token } from "contracts/token/Token.sol";

/// @title TokenHandler
/// @notice The actions the token invariant suite performs in random order: mints, burns, transfers, freezes, pauses,
///  registrations and recoveries.
/// @dev Forge calls the external functions of this contract in random sequences, with random arguments. Each
///  function turns its random "seed" arguments into a valid choice (an actor, an amount), performs the action with
///  `vm.prank` as the right account, and swallows the revert if the token refuses it. Token holders are limited to a
///  fixed set of actors, so that the invariant contract can add up every balance.
///
///  Before each holder-initiated transfer the handler records the gates the token must enforce (pause, frozen
///  wallets, frozen tokens, recipient eligibility, compliance). If the transfer then succeeds although a gate
///  was closed, a leak flag is raised for the invariant contract to report. Ghost variables track the supply
///  movements independently of the token.
contract TokenHandler is Test {

    /// @dev The gates a holder transfer must pass, read just before the transfer, and the two balances before it.
    struct TransferGates {
        bool paused; // the token is paused
        bool frozenWallet; // the sender or the recipient is frozen
        bool beyondFreeBalance; // the amount is above the sender's balance minus its frozen tokens
        bool recipientUnverified; // the identity registry does not verify the recipient
        bool complianceRefuses; // the compliance refuses the transfer
        uint256 fromBalance;
        uint256 toBalance;
    }

    /// @dev Upper bound of a minted, frozen or approved amount.
    uint256 internal constant MAX_AMOUNT = 1e24;

    Token public immutable token;
    IdentityRegistry public immutable identityRegistry;
    ModularCompliance public immutable compliance;
    TestModule public immutable blockingModule;

    /// @dev Agent of the token and of its identity registry.
    address public immutable agent;
    /// @dev Owner of the compliance, the only account that can switch the blocking module.
    address public immutable complianceOwner;
    /// @dev Spends the allowances the holders give in `transferFrom`.
    address public immutable spender;

    /// @dev Charlie: an identity holding a valid claim, registered and unregistered by `toggleCharlieRegistration`.
    address public immutable charlieWallet;
    IIdentity public immutable charlieIdentity;

    /// @dev Bob's two wallets, both management keys of his identity: recovery moves his position between them.
    address public immutable bobWallet;
    address public immutable bobRecoveryWallet;
    IIdentity public immutable bobIdentity;

    /// @dev Alice, Bob, Charlie and Bob's recovery wallet.
    address[] internal actors;

    // ----- Ghost state -----

    /// @notice The total minted and burned through the handler, counted apart from the token.
    uint256 public ghostMinted;
    uint256 public ghostBurned;

    // Leak flags: each one is raised when an action succeeded that a gate should have stopped.
    bool public pausedTransferLeak; // a holder transfer succeeded while the token was paused
    bool public frozenWalletLeak; // a holder transfer succeeded from or to a frozen wallet
    bool public frozenTokensLeak; // a holder transfer spent more than the free balance
    bool public unverifiedRecipientLeak; // tokens landed on a wallet that was not verified
    bool public complianceLeak; // a holder transfer or a mint succeeded while the compliance refused it
    bool public balanceAccountingLeak; // a transfer did not move exactly the amount
    bool public allowanceAccountingLeak; // a transferFrom went beyond the allowance or spent another amount from it

    // ----- Call counters (for the invariant summary) -----

    uint256 public callsMint;
    uint256 public callsBurn;
    uint256 public callsTransfer;
    uint256 public callsTransferFrom;
    uint256 public callsForcedTransfer;
    uint256 public callsFreeze;
    uint256 public callsUnfreeze;
    uint256 public callsSetAddressFrozen;
    uint256 public callsSetPaused;
    uint256 public callsSetComplianceBlocking;
    uint256 public callsToggleCharlie;
    uint256 public callsRecoverBob;
    uint256 public successfulTransfers;

    constructor(
        Token _token,
        TestModule _blockingModule,
        address _agent,
        address _complianceOwner,
        address _spender,
        address[] memory _actors,
        address _charlieWallet,
        IIdentity _charlieIdentity,
        address _bobWallet,
        address _bobRecoveryWallet,
        IIdentity _bobIdentity
    ) {
        token = _token;
        identityRegistry = IdentityRegistry(address(_token.identityRegistry()));
        compliance = ModularCompliance(address(_token.compliance()));
        blockingModule = _blockingModule;
        agent = _agent;
        complianceOwner = _complianceOwner;
        spender = _spender;
        actors = _actors;
        charlieWallet = _charlieWallet;
        charlieIdentity = _charlieIdentity;
        bobWallet = _bobWallet;
        bobRecoveryWallet = _bobRecoveryWallet;
        bobIdentity = _bobIdentity;
    }

    // ----- Agent transitions -----

    /// @dev A mint must reach only a verified wallet, and only when the compliance allows it.
    function mint(uint256 _actorSeed, uint256 _amount) external {
        ++callsMint;
        address to = _pickActor(_actorSeed);
        uint256 amount = bound(_amount, 0, MAX_AMOUNT);
        bool recipientUnverified = !identityRegistry.isVerified(to);
        bool complianceRefuses = !compliance.canTransfer(address(0), to, amount);

        vm.prank(agent);
        try token.mint(to, amount) {
            ghostMinted += amount;
            if (recipientUnverified) {
                unverifiedRecipientLeak = true;
            }
            if (complianceRefuses) {
                complianceLeak = true;
            }
        } catch { }
    }

    function burn(uint256 _actorSeed, uint256 _amount) external {
        ++callsBurn;
        address from = _pickActor(_actorSeed);
        uint256 amount = bound(_amount, 0, token.balanceOf(from));

        vm.prank(agent);
        try token.burn(from, amount) {
            ghostBurned += amount;
        } catch { }
    }

    /// @dev Bypasses the pause, the frozen flags, the frozen tokens and the compliance, but not eligibility.
    function forcedTransfer(uint256 _fromSeed, uint256 _toSeed, uint256 _amount) external {
        ++callsForcedTransfer;
        address from = _pickActor(_fromSeed);
        address to = _pickActor(_toSeed);
        uint256 amount = bound(_amount, 0, token.balanceOf(from));
        bool recipientUnverified = !identityRegistry.isVerified(to);

        vm.prank(agent);
        try token.forcedTransfer(from, to, amount) {
            if (recipientUnverified) {
                unverifiedRecipientLeak = true;
            }
        } catch { }
    }

    function freezePartialTokens(uint256 _actorSeed, uint256 _amount) external {
        ++callsFreeze;
        address user = _pickActor(_actorSeed);
        uint256 amount = bound(_amount, 0, MAX_AMOUNT);
        vm.prank(agent);
        try token.freezePartialTokens(user, amount) { } catch { }
    }

    function unfreezePartialTokens(uint256 _actorSeed, uint256 _amount) external {
        ++callsUnfreeze;
        address user = _pickActor(_actorSeed);
        uint256 amount = bound(_amount, 0, MAX_AMOUNT);
        vm.prank(agent);
        try token.unfreezePartialTokens(user, amount) { } catch { }
    }

    /// @dev Freezes the wallet one time in four and unfreezes it otherwise, so that transfers keep getting through.
    function setAddressFrozen(uint256 _actorSeed, uint256 _freezeSeed) external {
        ++callsSetAddressFrozen;
        address user = _pickActor(_actorSeed);
        vm.prank(agent);
        token.setAddressFrozen(user, _closesTheGate(_freezeSeed));
    }

    /// @dev Pauses the token one time in four and unpauses it otherwise.
    function setPaused(uint256 _pauseSeed) external {
        ++callsSetPaused;
        bool pause = _closesTheGate(_pauseSeed);
        if (pause == token.paused()) {
            return;
        }
        vm.prank(agent);
        if (pause) {
            token.pause();
        } else {
            token.unpause();
        }
    }

    /// @dev Registers Charlie, who holds a valid claim, or unregisters him. An unregistered wallet keeps its tokens.
    function toggleCharlieRegistration() external {
        ++callsToggleCharlie;
        vm.startPrank(agent);
        if (identityRegistry.contains(charlieWallet)) {
            identityRegistry.deleteIdentity(charlieWallet);
        } else {
            identityRegistry.registerIdentity(charlieWallet, charlieIdentity, 0);
        }
        vm.stopPrank();
    }

    /// @dev Recovers Bob's position from the wallet registered for his identity to his other wallet.
    function recoverBob() external {
        ++callsRecoverBob;
        bool bobWalletRegistered = identityRegistry.contains(bobWallet);
        address lostWallet = bobWalletRegistered ? bobWallet : bobRecoveryWallet;
        address newWallet = bobWalletRegistered ? bobRecoveryWallet : bobWallet;

        vm.prank(agent);
        try token.recoveryAddress(lostWallet, newWallet, address(bobIdentity)) { } catch { }
    }

    // ----- Compliance transition -----

    /// @dev Makes the module refuse every transfer one time in four, and accept them otherwise.
    function setComplianceBlocking(uint256 _blockSeed) external {
        ++callsSetComplianceBlocking;
        bytes memory callData = abi.encodeCall(TestModule.blockModule, (_closesTheGate(_blockSeed)));
        vm.prank(complianceOwner);
        compliance.callModuleFunction(callData, address(blockingModule));
    }

    // ----- Holder transitions -----

    /// @dev The amount may exceed the free balance on purpose, so that the frozen-tokens gate is exercised.
    function transfer(uint256 _fromSeed, uint256 _toSeed, uint256 _amount) external {
        ++callsTransfer;
        address from = _pickActor(_fromSeed);
        address to = _pickActor(_toSeed);
        uint256 amount = _boundTransferAmount(from, _amount);
        TransferGates memory gates = _readGates(from, to, amount);

        vm.prank(from);
        try token.transfer(to, amount) returns (bool success) {
            if (success) {
                _recordSuccessfulTransfer(from, to, amount, gates);
            }
        } catch { }
    }

    function transferFrom(uint256 _fromSeed, uint256 _toSeed, uint256 _amount, uint256 _allowance) external {
        ++callsTransferFrom;
        address from = _pickActor(_fromSeed);
        address to = _pickActor(_toSeed);
        uint256 amount = _boundTransferAmount(from, _amount);
        // Mostly enough allowance, sometimes too little: both paths of the allowance check get exercised.
        uint256 allowance = bound(_allowance, 0, amount + MAX_AMOUNT);
        vm.prank(from);
        token.approve(spender, allowance);
        TransferGates memory gates = _readGates(from, to, amount);

        vm.prank(spender);
        try token.transferFrom(from, to, amount) returns (bool success) {
            if (!success) {
                return;
            }
            _recordSuccessfulTransfer(from, to, amount, gates);
            if (amount > allowance || token.allowance(from, spender) != allowance - amount) {
                allowanceAccountingLeak = true;
            }
        } catch { }
    }

    // ----- Views used by the invariant contract -----

    /// @notice The number of actors, the only wallets that can hold tokens.
    function actorCount() external view returns (uint256) {
        return actors.length;
    }

    /// @notice The actor at `_index`.
    function actorAt(uint256 _index) external view returns (address) {
        return actors[_index];
    }

    // ----- Internals -----

    /// @dev The actor that a random `_seed` picks.
    function _pickActor(uint256 _seed) private view returns (address) {
        return actors[_seed % actors.length];
    }

    /// @dev One time in four: the gate closes.
    function _closesTheGate(uint256 _seed) private pure returns (bool) {
        return _seed % 4 == 0;
    }

    /// @dev Between 1 and the whole balance, frozen tokens included, so that the frozen-tokens gate gets exercised.
    ///  ModularCompliance refuses a transfer of 0, which would only ever revert.
    function _boundTransferAmount(address _from, uint256 _amount) private view returns (uint256) {
        uint256 balance = token.balanceOf(_from);
        return balance == 0 ? 0 : bound(_amount, 1, balance);
    }

    /// @dev Reads, before a transfer, which gates are closed and the two balances.
    function _readGates(address _from, address _to, uint256 _amount) private view returns (TransferGates memory) {
        uint256 fromBalance = token.balanceOf(_from);
        return TransferGates({
            paused: token.paused(),
            frozenWallet: token.isFrozen(_from) || token.isFrozen(_to),
            beyondFreeBalance: _amount > fromBalance - token.getFrozenTokens(_from),
            recipientUnverified: !identityRegistry.isVerified(_to),
            complianceRefuses: !compliance.canTransfer(_from, _to, _amount),
            fromBalance: fromBalance,
            toBalance: token.balanceOf(_to)
        });
    }

    /// @dev Raises a leak flag for each gate that was closed before a transfer that still succeeded, and checks that
    ///  the transfer moved exactly `_amount` (nothing moves when a wallet transfers to itself).
    function _recordSuccessfulTransfer(address _from, address _to, uint256 _amount, TransferGates memory _gates)
        private
    {
        ++successfulTransfers;
        if (_gates.paused) {
            pausedTransferLeak = true;
        }
        if (_gates.frozenWallet) {
            frozenWalletLeak = true;
        }
        if (_gates.beyondFreeBalance) {
            frozenTokensLeak = true;
        }
        if (_gates.recipientUnverified) {
            unverifiedRecipientLeak = true;
        }
        if (_gates.complianceRefuses) {
            complianceLeak = true;
        }

        bool selfTransfer = _from == _to;
        uint256 expectedFrom = selfTransfer ? _gates.fromBalance : _gates.fromBalance - _amount;
        uint256 expectedTo = selfTransfer ? _gates.toBalance : _gates.toBalance + _amount;
        if (token.balanceOf(_from) != expectedFrom || token.balanceOf(_to) != expectedTo) {
            balanceAccountingLeak = true;
        }
    }

}
