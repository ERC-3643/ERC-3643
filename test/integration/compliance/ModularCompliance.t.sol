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
import { NonPlugAndPlayModule } from "test/integration/mocks/NonPlugAndPlayModule.sol";

contract ModularComplianceTest is TREXSuiteTest {

    /// @dev Mirror IModularCompliance and IToken: solc 0.8.17 cannot emit an event through its interface name.
    event TokenBound(address _token);
    event TokenUnbound(address _token);
    event ModuleAdded(address indexed _module);
    event ModuleRemoved(address indexed _module);
    event ComplianceAdded(address indexed _compliance);
    event ModuleInteraction(address indexed target, bytes4 selector);

    /// @dev Any payload works: the calls under test revert on the caller or on the module before using it.
    bytes internal constant ARBITRARY_CALL_DATA = "arbitrary call data, 32 bytes!!!";

    /// @dev Behind a proxy of the suite's implementation authority, owned by `deployer`, not bound to any token.
    ModularCompliance internal compliance;

    /// @dev Deployed without proxy and initialized, owned by `deployer`, not bound to any token.
    ModularCompliance internal complianceBeta;

    function setUp() public override {
        super.setUp();
        compliance = _deployModularComplianceProxy();
        complianceBeta = _deployModularCompliance();
    }

    // ----- init -----

    function test_init_RevertWhen_AlreadyInitialized() public {
        vm.expectRevert(bytes("Initializable: contract is already initialized"));
        compliance.init();
    }

    // ----- bindToken -----

    function test_bindToken_RevertWhen_SenderIsNeitherTheOwnerNorTheToken() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("only owner or token can call"));
        compliance.bindToken(address(token));
    }

    function test_bindToken_RevertWhen_AlreadyBoundAndSenderIsNotTheToken() public {
        ModularCompliance boundCompliance = _deployModularCompliance();
        vm.prank(deployer);
        boundCompliance.bindToken(address(token));

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("only owner or token can call"));
        boundCompliance.bindToken(address(token));
    }

    function test_bindToken_BindsTheNewCompliance_WhenCalledByTheToken() public {
        ModularCompliance boundCompliance = _deployModularCompliance();
        vm.prank(deployer);
        boundCompliance.bindToken(address(token));
        ModularCompliance newCompliance = new ModularCompliance();

        vm.expectEmit(address(newCompliance));
        emit TokenBound(address(token));
        vm.expectEmit(address(token));
        emit ComplianceAdded(address(newCompliance));
        vm.prank(deployer);
        token.setCompliance(address(newCompliance));
    }

    function test_bindToken_RevertWhen_TokenIsTheZeroAddress() public {
        ModularCompliance freshCompliance = _deployModularCompliance();

        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        freshCompliance.bindToken(address(0));
    }

    // ----- unbindToken -----

    function test_unbindToken_RevertWhen_SenderIsNeitherTheOwnerNorTheToken() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("only owner or token can call"));
        compliance.unbindToken(address(token));
    }

    function test_unbindToken_RevertWhen_TokenIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        compliance.unbindToken(address(0));
    }

    function test_unbindToken_RevertWhen_TokenIsNotBound() public {
        ModularCompliance freshCompliance = _deployModularCompliance();

        vm.prank(deployer);
        vm.expectRevert(bytes("This token is not bound"));
        freshCompliance.unbindToken(address(token));
    }

    function test_unbindToken_BindsTheNewCompliance_WhenTheTokenSwitchesCompliance() public {
        vm.prank(deployer);
        token.setCompliance(address(compliance));

        vm.expectEmit(address(compliance));
        emit TokenUnbound(address(token));
        vm.expectEmit(address(complianceBeta));
        emit TokenBound(address(token));
        vm.expectEmit(address(token));
        emit ComplianceAdded(address(complianceBeta));
        vm.prank(deployer);
        token.setCompliance(address(complianceBeta));

        assertEq(complianceBeta.getTokenBound(), address(token), "token bound to the new compliance");
    }

    // ----- addModule -----

    function test_addModule_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        compliance.addModule(address(0));
    }

    function test_addModule_RevertWhen_ModuleIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        compliance.addModule(address(0));
    }

    function test_addModule_RevertWhen_ModuleIsAlreadyBound() public {
        TestModule module = _deployTestModule();
        vm.startPrank(deployer);
        compliance.addModule(address(module));

        vm.expectRevert(bytes("module already bound"));
        compliance.addModule(address(module));
        vm.stopPrank();
    }

    function test_addModule_AddsAPlugAndPlayModule() public {
        TestModule module = _deployTestModule();

        vm.expectEmit(address(compliance));
        emit ModuleAdded(address(module));
        vm.prank(deployer);
        compliance.addModule(address(module));

        address[] memory modules = compliance.getModules();
        assertEq(modules.length, 1, "one module bound");
        assertEq(modules[0], address(module), "bound module");
    }

    function test_addModule_AddsAModuleThatAcceptsTheCompliance() public {
        NonPlugAndPlayModule module = new NonPlugAndPlayModule(true);

        vm.expectEmit(address(compliance));
        emit ModuleAdded(address(module));
        vm.prank(deployer);
        compliance.addModule(address(module));

        assertTrue(compliance.isModuleBound(address(module)), "module bound");
        assertTrue(module.isComplianceBound(address(compliance)), "compliance bound on the module side");
    }

    function test_addModule_RevertWhen_AModuleThatIsNotPlugAndPlayRefusesTheCompliance() public {
        NonPlugAndPlayModule module = new NonPlugAndPlayModule(false);

        vm.prank(deployer);
        vm.expectRevert(bytes("compliance is not suitable for binding to the module"));
        compliance.addModule(address(module));
    }

    function test_addModule_RevertWhen_TwentyFiveModulesAreAlreadyBound() public {
        for (uint256 i = 0; i < 25; ++i) {
            TestModule boundModule = _deployTestModule();
            vm.prank(deployer);
            compliance.addModule(address(boundModule));
        }
        TestModule module = _deployTestModule();

        vm.prank(deployer);
        vm.expectRevert(bytes("cannot add more than 25 modules"));
        compliance.addModule(address(module));
    }

    // ----- removeModule -----

    function test_removeModule_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        compliance.removeModule(address(0));
    }

    function test_removeModule_RevertWhen_ModuleIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        compliance.removeModule(address(0));
    }

    function test_removeModule_RevertWhen_ModuleIsNotBound() public {
        TestModule module = _deployTestModule();

        vm.prank(deployer);
        vm.expectRevert(bytes("module not bound"));
        compliance.removeModule(address(module));
    }

    function test_removeModule_RemovesTheModule() public {
        TestModule module = _deployTestModule();
        TestModule moduleB = _deployTestModule();
        vm.startPrank(deployer);
        compliance.addModule(address(module));
        compliance.addModule(address(moduleB));

        vm.expectEmit(address(compliance));
        emit ModuleRemoved(address(moduleB));
        compliance.removeModule(address(moduleB));
        vm.stopPrank();

        assertFalse(compliance.isModuleBound(address(moduleB)), "module B should no longer be bound");
    }

    // ----- transferred -----

    function test_transferred_RevertWhen_SenderIsNotTheBoundToken() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("error : this address is not a token bound to the compliance contract"));
        compliance.transferred(address(0), address(0), 0);
    }

    function test_transferred_RevertWhen_FromIsTheZeroAddress() public {
        ModularCompliance walletBoundCompliance = _deployComplianceBoundToCharlieWallet();

        vm.prank(charlieWallet);
        vm.expectRevert(bytes("invalid argument - zero address"));
        walletBoundCompliance.transferred(address(0), bobWallet, 10);
    }

    function test_transferred_RevertWhen_ToIsTheZeroAddress() public {
        ModularCompliance walletBoundCompliance = _deployComplianceBoundToCharlieWallet();

        vm.prank(charlieWallet);
        vm.expectRevert(bytes("invalid argument - zero address"));
        walletBoundCompliance.transferred(aliceWallet, address(0), 10);
    }

    function test_transferred_RevertWhen_AmountIsZero() public {
        ModularCompliance walletBoundCompliance = _deployComplianceBoundToCharlieWallet();

        vm.prank(charlieWallet);
        vm.expectRevert(bytes("invalid argument - no value transfer"));
        walletBoundCompliance.transferred(aliceWallet, bobWallet, 0);
    }

    function test_transferred_UpdatesTheModules() public {
        ModularCompliance walletBoundCompliance = _deployComplianceBoundToCharlieWallet();

        vm.prank(charlieWallet);
        walletBoundCompliance.transferred(aliceWallet, bobWallet, 10);
    }

    // ----- created -----

    function test_created_RevertWhen_SenderIsNotTheBoundToken() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("error : this address is not a token bound to the compliance contract"));
        compliance.created(address(0), 0);
    }

    function test_created_RevertWhen_ToIsTheZeroAddress() public {
        ModularCompliance walletBoundCompliance = _deployComplianceBoundToCharlieWallet();

        vm.prank(charlieWallet);
        vm.expectRevert(bytes("invalid argument - zero address"));
        walletBoundCompliance.created(address(0), 10);
    }

    function test_created_RevertWhen_AmountIsZero() public {
        ModularCompliance walletBoundCompliance = _deployComplianceBoundToCharlieWallet();

        vm.prank(charlieWallet);
        vm.expectRevert(bytes("invalid argument - no value mint"));
        walletBoundCompliance.created(bobWallet, 0);
    }

    function test_created_UpdatesTheModules() public {
        ModularCompliance walletBoundCompliance = _deployComplianceBoundToCharlieWallet();

        vm.prank(charlieWallet);
        walletBoundCompliance.created(bobWallet, 10);
    }

    // ----- destroyed -----

    function test_destroyed_RevertWhen_SenderIsNotTheBoundToken() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("error : this address is not a token bound to the compliance contract"));
        compliance.destroyed(address(0), 0);
    }

    function test_destroyed_RevertWhen_FromIsTheZeroAddress() public {
        ModularCompliance walletBoundCompliance = _deployComplianceBoundToCharlieWallet();

        vm.prank(charlieWallet);
        vm.expectRevert(bytes("invalid argument - zero address"));
        walletBoundCompliance.destroyed(address(0), 10);
    }

    function test_destroyed_RevertWhen_AmountIsZero() public {
        ModularCompliance walletBoundCompliance = _deployComplianceBoundToCharlieWallet();

        vm.prank(charlieWallet);
        vm.expectRevert(bytes("invalid argument - no value burn"));
        walletBoundCompliance.destroyed(aliceWallet, 0);
    }

    function test_destroyed_UpdatesTheModules() public {
        ModularCompliance walletBoundCompliance = _deployComplianceBoundToCharlieWallet();

        vm.prank(charlieWallet);
        walletBoundCompliance.destroyed(aliceWallet, 10);
    }

    // ----- callModuleFunction -----

    function test_callModuleFunction_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        compliance.callModuleFunction(ARBITRARY_CALL_DATA, address(0));
    }

    function test_callModuleFunction_RevertWhen_ModuleIsNotBound() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("call only on bound module"));
        compliance.callModuleFunction(ARBITRARY_CALL_DATA, address(0));
    }

    function test_callModuleFunction_CallsTheModuleAsTheCompliance() public {
        TestModule module = _deployTestModule();
        bytes memory callData = abi.encodeCall(TestModule.blockModule, (true));
        vm.startPrank(deployer);
        compliance.addModule(address(module));

        vm.expectEmit(address(compliance));
        emit ModuleInteraction(address(module), TestModule.blockModule.selector);
        compliance.callModuleFunction(callData, address(module));
        vm.stopPrank();

        assertFalse(module.moduleCheck(aliceWallet, bobWallet, 1, address(compliance)), "the module now blocks");
    }

    function test_callModuleFunction_RevertWhen_TheModuleCallReverts() public {
        NonPlugAndPlayModule module = new NonPlugAndPlayModule(true);
        bytes memory callData = abi.encodeCall(NonPlugAndPlayModule.setLimit, (address(complianceBeta), 1));
        vm.prank(deployer);
        compliance.addModule(address(module));

        // The module refuses the call: the compliance passes the revert reason on unchanged.
        vm.prank(deployer);
        vm.expectRevert(bytes("compliance not bound"));
        compliance.callModuleFunction(callData, address(module));
    }

    // ----- canTransfer -----

    function test_canTransfer_ReturnsTrue_WhenNoModuleIsBound() public view {
        assertTrue(compliance.canTransfer(aliceWallet, bobWallet, 1), "no module to block");
    }

    function test_canTransfer_ReturnsTrue_WhenEveryModuleAllows() public {
        ModularCompliance walletBoundCompliance = _deployComplianceBoundToCharlieWallet();

        assertTrue(walletBoundCompliance.canTransfer(aliceWallet, bobWallet, 1), "both modules allow");
    }

    // ----- Helpers -----

    /// @dev A compliance with two TestModules, bound to Charlie's wallet so that the tests can call the token-only
    ///  hooks (`transferred`, `created`, `destroyed`) as Charlie.
    function _deployComplianceBoundToCharlieWallet() private returns (ModularCompliance walletBoundCompliance) {
        walletBoundCompliance = _deployModularCompliance();
        TestModule moduleA = _deployTestModule();
        TestModule moduleB = _deployTestModule();

        vm.startPrank(deployer);
        walletBoundCompliance.addModule(address(moduleA));
        walletBoundCompliance.addModule(address(moduleB));
        walletBoundCompliance.bindToken(charlieWallet);
        vm.stopPrank();
    }

}
