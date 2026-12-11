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

/// @title AuthTokenFuzzTest
/// @notice Checks that every restricted function of the token refuses any caller without the role it requires:
///  an agent for the supply and freeze operations, the owner for the settings.
/// @dev Each test takes a random caller from Forge and runs 2,000 times. `vm.assume` discards the callers that do
///  hold the role, and the zero address, which sends no transaction and which the agent lists reject. A test passes
///  when the call reverts with the role check's message. Starts from the suite of {TREXSuiteTest}: `deployer` owns
///  every contract, `tokenAgent` is agent of the token and of the identity registry.
contract AuthTokenFuzzTest is TREXSuiteTest {

    /// @dev The revert reasons of the role checks, as the contracts write them.
    bytes internal constant NOT_OWNER = "Ownable: caller is not the owner";
    bytes internal constant NOT_AGENT = "AgentRole: caller does not have the Agent role";

    // ----- Token: agent -----

    function testFuzz_tokenMint_RevertWhen_CallerIsNotAnAgent(address _caller, address _to, uint256 _amount) public {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.mint(_to, _amount);
    }

    function testFuzz_tokenBatchMint_RevertWhen_CallerIsNotAnAgent(address _caller, address _to, uint256 _amount)
        public
    {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.batchMint(_addresses(_to), _uintArray(_amount));
    }

    function testFuzz_tokenBurn_RevertWhen_CallerIsNotAnAgent(address _caller, address _from, uint256 _amount) public {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.burn(_from, _amount);
    }

    function testFuzz_tokenForcedTransfer_RevertWhen_CallerIsNotAnAgent(
        address _caller,
        address _from,
        address _to,
        uint256 _amount
    ) public {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.forcedTransfer(_from, _to, _amount);
    }

    function testFuzz_tokenPause_RevertWhen_CallerIsNotAnAgent(address _caller) public {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.pause();
    }

    function testFuzz_tokenUnpause_RevertWhen_CallerIsNotAnAgent(address _caller) public {
        _assumeNotTokenAgent(_caller);
        vm.prank(tokenAgent);
        token.pause();

        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.unpause();
    }

    function testFuzz_tokenSetAddressFrozen_RevertWhen_CallerIsNotAnAgent(address _caller, address _user, bool _freeze)
        public
    {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.setAddressFrozen(_user, _freeze);
    }

    function testFuzz_tokenFreezePartialTokens_RevertWhen_CallerIsNotAnAgent(
        address _caller,
        address _user,
        uint256 _amount
    ) public {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.freezePartialTokens(_user, _amount);
    }

    function testFuzz_tokenUnfreezePartialTokens_RevertWhen_CallerIsNotAnAgent(
        address _caller,
        address _user,
        uint256 _amount
    ) public {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.unfreezePartialTokens(_user, _amount);
    }

    function testFuzz_tokenRecoveryAddress_RevertWhen_CallerIsNotAnAgent(address _caller, address _newWallet) public {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.recoveryAddress(bobWallet, _newWallet, address(bobIdentity));
    }

    // ----- Token: owner -----

    function testFuzz_tokenSetName_RevertWhen_CallerIsNotTheOwner(address _caller, string calldata _name) public {
        vm.assume(_caller != deployer);
        vm.prank(_caller);
        vm.expectRevert(NOT_OWNER);
        token.setName(_name);
    }

    function testFuzz_tokenSetSymbol_RevertWhen_CallerIsNotTheOwner(address _caller, string calldata _symbol) public {
        vm.assume(_caller != deployer);
        vm.prank(_caller);
        vm.expectRevert(NOT_OWNER);
        token.setSymbol(_symbol);
    }

    function testFuzz_tokenSetOnchainID_RevertWhen_CallerIsNotTheOwner(address _caller, address _onchainID) public {
        vm.assume(_caller != deployer);
        vm.prank(_caller);
        vm.expectRevert(NOT_OWNER);
        token.setOnchainID(_onchainID);
    }

    function testFuzz_tokenSetIdentityRegistry_RevertWhen_CallerIsNotTheOwner(address _caller, address _registry)
        public
    {
        vm.assume(_caller != deployer);
        vm.prank(_caller);
        vm.expectRevert(NOT_OWNER);
        token.setIdentityRegistry(_registry);
    }

    function testFuzz_tokenSetCompliance_RevertWhen_CallerIsNotTheOwner(address _caller, address _compliance) public {
        vm.assume(_caller != deployer);
        vm.prank(_caller);
        vm.expectRevert(NOT_OWNER);
        token.setCompliance(_compliance);
    }

    function testFuzz_tokenAddAgent_RevertWhen_CallerIsNotTheOwner(address _caller, address _agent) public {
        vm.assume(_caller != deployer);
        vm.prank(_caller);
        vm.expectRevert(NOT_OWNER);
        token.addAgent(_agent);
    }

    function testFuzz_tokenRemoveAgent_RevertWhen_CallerIsNotTheOwner(address _caller) public {
        vm.assume(_caller != deployer);
        vm.prank(_caller);
        vm.expectRevert(NOT_OWNER);
        token.removeAgent(tokenAgent);
    }

    function testFuzz_tokenTransferOwnership_RevertWhen_CallerIsNotTheOwner(address _caller, address _newOwner) public {
        vm.assume(_caller != deployer);
        vm.prank(_caller);
        vm.expectRevert(NOT_OWNER);
        token.transferOwnership(_newOwner);
    }

    // ----- Helpers -----

    /// @dev No transaction comes from the zero address, and `isAgent` reverts on it (Roles rejects the zero address).
    function _assumeNotTokenAgent(address _caller) private view {
        vm.assume(_caller != address(0) && !token.isAgent(_caller));
    }

    /// @dev An address array of one element.
    function _addresses(address _account) private pure returns (address[] memory accounts) {
        accounts = new address[](1);
        accounts[0] = _account;
    }

}
