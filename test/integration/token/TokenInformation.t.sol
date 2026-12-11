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

contract TokenInformationTest is TREXSuiteTest {

    /// @dev Mirror IToken: solc 0.8.17 cannot emit an event through its interface name.
    event UpdatedTokenInformation(
        string indexed _newName,
        string indexed _newSymbol,
        uint8 _newDecimals,
        string _newVersion,
        address indexed _newOnchainID
    );
    event Paused(address _userAddress);
    event Unpaused(address _userAddress);
    event TokensUnfrozen(address indexed _userAddress, uint256 _amount);

    // ----- setName -----

    function test_setName_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        token.setName("My Token");
    }

    function test_setName_RevertWhen_NameIsEmpty() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - empty string"));
        token.setName("");
    }

    function test_setName_SetsTheName() public {
        (, string memory symbol, uint8 decimals, string memory version, address onchainID) = _tokenInformation();

        vm.expectEmit(address(token));
        emit UpdatedTokenInformation("Updated Test Token", symbol, decimals, version, onchainID);
        vm.prank(deployer);
        token.setName("Updated Test Token");

        assertEq(token.name(), "Updated Test Token", "name");
    }

    // ----- setSymbol -----

    function test_setSymbol_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        token.setSymbol("UpdtTK");
    }

    function test_setSymbol_RevertWhen_SymbolIsEmpty() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - empty string"));
        token.setSymbol("");
    }

    function test_setSymbol_SetsTheSymbol() public {
        (string memory name,, uint8 decimals, string memory version, address onchainID) = _tokenInformation();

        vm.expectEmit(address(token));
        emit UpdatedTokenInformation(name, "UpdtTK", decimals, version, onchainID);
        vm.prank(deployer);
        token.setSymbol("UpdtTK");

        assertEq(token.symbol(), "UpdtTK", "symbol");
    }

    // ----- setOnchainID -----

    function test_setOnchainID_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        token.setOnchainID(address(0));
    }

    function test_setOnchainID_SetsTheOnchainID() public {
        (string memory name, string memory symbol, uint8 decimals, string memory version,) = _tokenInformation();

        vm.expectEmit(address(token));
        emit UpdatedTokenInformation(name, symbol, decimals, version, address(0));
        vm.prank(deployer);
        token.setOnchainID(address(0));

        assertEq(token.onchainID(), address(0), "onchainID");
    }

    // ----- setIdentityRegistry -----

    function test_setIdentityRegistry_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        token.setIdentityRegistry(address(0));
    }

    // ----- totalSupply -----

    function test_totalSupply_ReturnsTheSumOfTheBalances() public view {
        uint256 balances = token.balanceOf(aliceWallet) + token.balanceOf(bobWallet);

        assertEq(token.totalSupply(), balances, "total supply");
    }

    // ----- setCompliance -----

    function test_setCompliance_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        token.setCompliance(address(0));
    }

    // ----- compliance -----

    function test_compliance_ReturnsTheComplianceAddress() public {
        ModularCompliance compliance = _deployModularComplianceProxy();

        vm.prank(deployer);
        token.setCompliance(address(compliance));

        assertEq(address(token.compliance()), address(compliance), "compliance");
    }

    // ----- pause -----

    function test_pause_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.pause();
    }

    function test_pause_PausesTheToken() public {
        vm.expectEmit(address(token));
        emit Paused(tokenAgent);
        vm.prank(tokenAgent);
        token.pause();

        assertTrue(token.paused(), "token should be paused");
    }

    function test_pause_RevertWhen_TokenIsPaused() public {
        vm.startPrank(tokenAgent);
        token.pause();

        vm.expectRevert(bytes("Pausable: paused"));
        token.pause();
        vm.stopPrank();
    }

    // ----- unpause -----

    function test_unpause_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.unpause();
    }

    function test_unpause_UnpausesTheToken() public {
        vm.startPrank(tokenAgent);
        token.pause();

        vm.expectEmit(address(token));
        emit Unpaused(tokenAgent);
        token.unpause();
        vm.stopPrank();

        assertFalse(token.paused(), "token should be unpaused");
    }

    function test_unpause_RevertWhen_TokenIsNotPaused() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Pausable: not paused"));
        token.unpause();
    }

    // ----- setAddressFrozen -----

    function test_setAddressFrozen_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.setAddressFrozen(anotherWallet, true);
    }

    // ----- freezePartialTokens -----

    function test_freezePartialTokens_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.freezePartialTokens(anotherWallet, 1);
    }

    function test_freezePartialTokens_RevertWhen_AmountExceedsTheBalance() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Amount exceeds available balance"));
        token.freezePartialTokens(anotherWallet, 1);
    }

    // ----- unfreezePartialTokens -----

    function test_unfreezePartialTokens_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        token.unfreezePartialTokens(anotherWallet, 1);
    }

    function test_unfreezePartialTokens_ReleasesTheTokens() public {
        vm.startPrank(tokenAgent);
        token.freezePartialTokens(aliceWallet, 300);

        vm.expectEmit(address(token));
        emit TokensUnfrozen(aliceWallet, 100);
        token.unfreezePartialTokens(aliceWallet, 100);
        vm.stopPrank();

        assertEq(token.getFrozenTokens(aliceWallet), 200, "frozen tokens");
    }

    function test_unfreezePartialTokens_RevertWhen_AmountExceedsTheFrozenTokens() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("Amount should be less than or equal to frozen tokens"));
        token.unfreezePartialTokens(anotherWallet, 1);
    }

    // ----- Helpers -----

    function _tokenInformation()
        private
        view
        returns (string memory name, string memory symbol, uint8 decimals, string memory version, address onchainID)
    {
        return (token.name(), token.symbol(), token.decimals(), token.version(), token.onchainID());
    }

}
