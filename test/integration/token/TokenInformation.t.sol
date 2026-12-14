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

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title TokenInformationTest
/// @notice Tests the token's settings and the agent's controls: name, symbol, ONCHAINID, identity registry,
///  compliance, pause, and the freezing of wallets and of part of a balance.
/// @dev Starts from the suite of {TREXSuiteTest}: `deployer` owns the token, `tokenAgent` is its agent, the token is
///  unpaused, Alice holds ALICE_INITIAL_BALANCE tokens and Bob BOB_INITIAL_BALANCE. `anotherWallet` holds no token.
contract TokenInformationTest is TREXSuiteTest {

    /// @dev The five values that UpdatedTokenInformation reports.
    struct TokenInformation {
        string name;
        string symbol;
        uint8 decimals;
        string version;
        address onchainID;
    }

    /// @dev Copies of the events of IToken that the tests expect. Solidity 0.8.17 cannot emit an event declared in
    ///  another contract (`emit IToken.Event` needs 0.8.21), so `vm.expectEmit` is given these.
    event UpdatedTokenInformation(
        string indexed _newName,
        string indexed _newSymbol,
        uint8 _newDecimals,
        string _newVersion,
        address indexed _newOnchainID
    );
    event IdentityRegistryAdded(address indexed _identityRegistry);
    event ComplianceAdded(address indexed _compliance);
    event AddressFrozen(address indexed _userAddress, bool indexed _isFrozen, address indexed _owner);
    event TokensFrozen(address indexed _userAddress, uint256 _amount);
    event TokensUnfrozen(address indexed _userAddress, uint256 _amount);
    event Paused(address _userAddress);
    event Unpaused(address _userAddress);

    // ----- setName -----

    function test_setName_SetsTheName() public {
        TokenInformation memory before = _tokenInformation();

        vm.expectEmit(address(token));
        emit UpdatedTokenInformation("New Name", before.symbol, before.decimals, before.version, before.onchainID);
        vm.prank(deployer);
        token.setName("New Name");

        assertEq(token.name(), "New Name", "name");
    }

    function test_setName_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        token.setName("New Name");
    }

    function test_setName_RevertWhen_NameIsEmpty() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - empty string"));
        token.setName("");
    }

    // ----- setSymbol -----

    function test_setSymbol_SetsTheSymbol() public {
        TokenInformation memory before = _tokenInformation();

        vm.expectEmit(address(token));
        emit UpdatedTokenInformation(before.name, "NEW", before.decimals, before.version, before.onchainID);
        vm.prank(deployer);
        token.setSymbol("NEW");

        assertEq(token.symbol(), "NEW", "symbol");
    }

    function test_setSymbol_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        token.setSymbol("NEW");
    }

    function test_setSymbol_RevertWhen_SymbolIsEmpty() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - empty string"));
        token.setSymbol("");
    }

    // ----- setOnchainID -----

    function test_setOnchainID_SetsTheOnchainID() public {
        TokenInformation memory before = _tokenInformation();
        address newTokenIdentity = makeAddr("newTokenIdentity");

        vm.expectEmit(address(token));
        emit UpdatedTokenInformation(before.name, before.symbol, before.decimals, before.version, newTokenIdentity);
        vm.prank(deployer);
        token.setOnchainID(newTokenIdentity);

        assertEq(token.onchainID(), newTokenIdentity, "onchainID");
    }

    function test_setOnchainID_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        token.setOnchainID(anotherWallet);
    }

    // ----- setIdentityRegistry -----

    function test_setIdentityRegistry_SetsTheRegistry() public {
        address newRegistry = makeAddr("newIdentityRegistry");

        vm.expectEmit(address(token));
        emit IdentityRegistryAdded(newRegistry);
        vm.prank(deployer);
        token.setIdentityRegistry(newRegistry);

        assertEq(address(token.identityRegistry()), newRegistry, "identity registry");
    }

    function test_setIdentityRegistry_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        token.setIdentityRegistry(anotherWallet);
    }

    // ----- setCompliance -----

    function test_setCompliance_BindsTheTokenToTheNewCompliance() public {
        ModularCompliance newCompliance = _deployModularComplianceProxy();

        vm.expectEmit(address(token));
        emit ComplianceAdded(address(newCompliance));
        vm.prank(deployer);
        token.setCompliance(address(newCompliance));

        assertEq(address(token.compliance()), address(newCompliance), "compliance of the token");
        assertEq(newCompliance.getTokenBound(), address(token), "token bound to the new compliance");
    }

    function test_setCompliance_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        token.setCompliance(anotherWallet);
    }

    // ----- totalSupply -----

    function test_totalSupply_ReturnsTheSumOfTheBalances() public view {
        assertEq(token.totalSupply(), ALICE_INITIAL_BALANCE + BOB_INITIAL_BALANCE, "total supply");
    }

    // ----- pause -----

    function test_pause_PausesTheToken() public {
        vm.expectEmit(address(token));
        emit Paused(tokenAgent);
        vm.prank(tokenAgent);
        token.pause();

        assertTrue(token.paused(), "token should be paused");
    }

    function test_pause_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.pause();
    }

    function test_pause_RevertWhen_TokenIsPaused() public {
        vm.startPrank(tokenAgent);
        token.pause();

        vm.expectRevert(bytes("Pausable: paused"));
        token.pause();
        vm.stopPrank();
    }

    // ----- unpause -----

    function test_unpause_UnpausesTheToken() public {
        vm.startPrank(tokenAgent);
        token.pause();

        vm.expectEmit(address(token));
        emit Unpaused(tokenAgent);
        token.unpause();
        vm.stopPrank();

        assertFalse(token.paused(), "token should be unpaused");
    }

    function test_unpause_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.unpause();
    }

    function test_unpause_RevertWhen_TokenIsNotPaused() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Pausable: not paused"));
        token.unpause();
    }

    // ----- setAddressFrozen -----

    function test_setAddressFrozen_FreezesAndUnfreezesTheWallet() public {
        vm.expectEmit(address(token));
        emit AddressFrozen(aliceWallet, true, tokenAgent);
        vm.prank(tokenAgent);
        token.setAddressFrozen(aliceWallet, true);
        assertTrue(token.isFrozen(aliceWallet), "alice should be frozen");

        vm.prank(tokenAgent);
        token.setAddressFrozen(aliceWallet, false);
        assertFalse(token.isFrozen(aliceWallet), "alice should be unfrozen");
    }

    function test_setAddressFrozen_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.setAddressFrozen(aliceWallet, true);
    }

    // ----- freezePartialTokens -----

    function test_freezePartialTokens_FreezesPartOfTheBalance() public {
        uint256 frozenAmount = 300;

        vm.expectEmit(address(token));
        emit TokensFrozen(aliceWallet, frozenAmount);
        vm.prank(tokenAgent);
        token.freezePartialTokens(aliceWallet, frozenAmount);

        assertEq(token.getFrozenTokens(aliceWallet), frozenAmount, "frozen tokens");
        assertEq(token.balanceOf(aliceWallet), ALICE_INITIAL_BALANCE, "freezing does not change the balance");
    }

    function test_freezePartialTokens_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.freezePartialTokens(aliceWallet, 1);
    }

    function test_freezePartialTokens_RevertWhen_AmountExceedsTheBalance() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Amount exceeds available balance"));
        token.freezePartialTokens(aliceWallet, ALICE_INITIAL_BALANCE + 1);
    }

    // ----- unfreezePartialTokens -----

    function test_unfreezePartialTokens_ReleasesTheTokens() public {
        uint256 frozenAmount = 300;
        uint256 unfrozenAmount = 100;
        vm.startPrank(tokenAgent);
        token.freezePartialTokens(aliceWallet, frozenAmount);

        vm.expectEmit(address(token));
        emit TokensUnfrozen(aliceWallet, unfrozenAmount);
        token.unfreezePartialTokens(aliceWallet, unfrozenAmount);
        vm.stopPrank();

        assertEq(token.getFrozenTokens(aliceWallet), frozenAmount - unfrozenAmount, "frozen tokens");
    }

    function test_unfreezePartialTokens_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.unfreezePartialTokens(aliceWallet, 1);
    }

    function test_unfreezePartialTokens_RevertWhen_AmountExceedsTheFrozenTokens() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Amount should be less than or equal to frozen tokens"));
        token.unfreezePartialTokens(aliceWallet, 1);
    }

    // ----- Helpers -----

    /// @dev The token's current information, to build the expected UpdatedTokenInformation event.
    function _tokenInformation() private view returns (TokenInformation memory information) {
        information = TokenInformation({
            name: token.name(),
            symbol: token.symbol(),
            decimals: token.decimals(),
            version: token.version(),
            onchainID: token.onchainID()
        });
    }

}
