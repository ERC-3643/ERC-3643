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

/// @title ModularComplianceTest
/// @notice Tests how a ModularCompliance is bound to its token, how its owner adds, removes and calls modules, and
///  how `canTransfer` combines the answers of the modules.
/// @dev Starts from the suite of {TREXSuiteTest}; the suite's token uses DefaultCompliance, not these compliances.
///  The hooks the token calls after a transfer, a mint or a burn are tested in {ModularComplianceHooksTest}.
contract ModularComplianceTest is TREXSuiteTest {

    /// @dev A compliance accepts at most 25 modules.
    uint256 internal constant MAX_MODULES = 25;

    /// @dev Any payload works: the calls that use it revert on the caller or on the module before reading it.
    bytes internal constant ARBITRARY_CALL_DATA = "arbitrary call data, 32 bytes!!!";

    /// @dev Copies of the events of IModularCompliance and IToken that the tests expect. Solidity 0.8.17 cannot emit an
    ///  event declared in another contract (`emit IModularCompliance.Event` needs 0.8.21), so `vm.expectEmit` is given
    ///  these.
    event TokenBound(address _token);
    event TokenUnbound(address _token);
    event ModuleAdded(address indexed _module);
    event ModuleRemoved(address indexed _module);
    event ComplianceAdded(address indexed _compliance);
    event ModuleInteraction(address indexed target, bytes4 selector);

    /// @dev Behind a proxy of the suite's implementation authority, owned by `deployer`, with no token and no module.
    ModularCompliance internal compliance;

    /// @dev Deployed without proxy, owned by `deployer`, with no token and no module.
    ModularCompliance internal secondCompliance;

    function setUp() public override {
        super.setUp();
        compliance = _deployModularComplianceProxy();
        secondCompliance = _deployModularCompliance();
    }

    // ----- init -----

    function test_init_RevertWhen_AlreadyInitialized() public {
        vm.expectRevert(bytes("Initializable: contract is already initialized"));
        compliance.init();
    }

    // ----- bindToken -----

    function test_bindToken_LetsTheOwnerBindAToken() public {
        vm.expectEmit(address(compliance));
        emit TokenBound(address(token));
        vm.prank(deployer);
        compliance.bindToken(address(token));

        assertEq(compliance.getTokenBound(), address(token), "bound token");
    }

    /// @dev This is what `Token.setCompliance` relies on: the token binds itself to its new compliance.
    function test_bindToken_LetsATokenBindItself_WhenNoTokenIsBound() public {
        vm.expectEmit(address(compliance));
        emit TokenBound(address(token));
        vm.prank(address(token));
        compliance.bindToken(address(token));

        assertEq(compliance.getTokenBound(), address(token), "bound token");
    }

    function test_bindToken_RevertWhen_SenderIsNeitherTheOwnerNorTheToken() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("only owner or token can call"));
        compliance.bindToken(address(token));
    }

    function test_bindToken_RevertWhen_ATokenIsBoundAndSenderIsAnotherToken() public {
        address otherToken = makeAddr("otherToken");
        vm.prank(deployer);
        compliance.bindToken(address(token));

        vm.prank(otherToken);
        vm.expectRevert(bytes("only owner or token can call"));
        compliance.bindToken(otherToken);
    }

    function test_bindToken_RevertWhen_TokenIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        compliance.bindToken(address(0));
    }

    // ----- unbindToken -----

    /// @dev `Token.setCompliance` unbinds the token from its old compliance before binding the new one.
    function test_unbindToken_UnbindsTheOldCompliance_WhenTheTokenSwitchesCompliance() public {
        vm.prank(deployer);
        token.setCompliance(address(compliance));

        vm.expectEmit(address(compliance));
        emit TokenUnbound(address(token));
        vm.expectEmit(address(secondCompliance));
        emit TokenBound(address(token));
        vm.expectEmit(address(token));
        emit ComplianceAdded(address(secondCompliance));
        vm.prank(deployer);
        token.setCompliance(address(secondCompliance));

        assertEq(compliance.getTokenBound(), address(0), "token of the old compliance");
        assertEq(secondCompliance.getTokenBound(), address(token), "token of the new compliance");
    }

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
        vm.prank(deployer);
        vm.expectRevert(bytes("This token is not bound"));
        compliance.unbindToken(address(token));
    }

    // ----- addModule -----

    function test_addModule_AddsAPlugAndPlayModule() public {
        TestModule module = _deployTestModule();

        vm.expectEmit(address(compliance));
        emit ModuleAdded(address(module));
        vm.prank(deployer);
        compliance.addModule(address(module));

        address[] memory modules = compliance.getModules();
        assertEq(modules.length, 1, "one module should be bound");
        assertEq(modules[0], address(module), "bound module");
    }

    /// @dev A module that is not plug and play is asked first whether it accepts the compliance.
    function test_addModule_AddsAModuleThatAcceptsTheCompliance() public {
        NonPlugAndPlayModule module = new NonPlugAndPlayModule({ _acceptsCompliances: true });

        vm.expectEmit(address(compliance));
        emit ModuleAdded(address(module));
        vm.prank(deployer);
        compliance.addModule(address(module));

        assertTrue(compliance.isModuleBound(address(module)), "the compliance should list the module");
        assertTrue(module.isComplianceBound(address(compliance)), "the module should list the compliance");
    }

    function test_addModule_RevertWhen_SenderIsNotTheOwner() public {
        TestModule module = _deployTestModule();

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        compliance.addModule(address(module));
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

    function test_addModule_RevertWhen_AModuleThatIsNotPlugAndPlayRefusesTheCompliance() public {
        NonPlugAndPlayModule module = new NonPlugAndPlayModule({ _acceptsCompliances: false });

        vm.prank(deployer);
        vm.expectRevert(bytes("compliance is not suitable for binding to the module"));
        compliance.addModule(address(module));
    }

    function test_addModule_RevertWhen_TwentyFiveModulesAreAlreadyBound() public {
        for (uint256 i = 0; i < MAX_MODULES; ++i) {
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

    /// @dev The compliance fills the gap with the last module, so the order of the others can change.
    function test_removeModule_RemovesTheModule() public {
        TestModule moduleA = _deployTestModule();
        TestModule moduleB = _deployTestModule();
        vm.startPrank(deployer);
        compliance.addModule(address(moduleA));
        compliance.addModule(address(moduleB));

        vm.expectEmit(address(compliance));
        emit ModuleRemoved(address(moduleA));
        compliance.removeModule(address(moduleA));
        vm.stopPrank();

        assertFalse(compliance.isModuleBound(address(moduleA)), "module A should no longer be bound");
        assertFalse(moduleA.isComplianceBound(address(compliance)), "module A should no longer list the compliance");
        address[] memory modules = compliance.getModules();
        assertEq(modules.length, 1, "one module should be left");
        assertEq(modules[0], address(moduleB), "module B should take the removed slot");
    }

    /// @dev The compliance searches its list for the module: here the module is second, after module A.
    function test_removeModule_RemovesAModuleListedAfterAnother() public {
        TestModule moduleA = _deployTestModule();
        TestModule moduleB = _deployTestModule();
        vm.startPrank(deployer);
        compliance.addModule(address(moduleA));
        compliance.addModule(address(moduleB));

        compliance.removeModule(address(moduleB));
        vm.stopPrank();

        address[] memory modules = compliance.getModules();
        assertEq(modules.length, 1, "one module should be left");
        assertEq(modules[0], address(moduleA), "module A should stay");
    }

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

    // ----- callModuleFunction -----

    /// @dev The owner configures a module through the compliance, because modules accept settings only from a bound
    ///  compliance.
    function test_callModuleFunction_CallsTheModuleAsTheCompliance() public {
        TestModule module = _deployTestModule();
        bytes memory callData = abi.encodeCall(TestModule.blockModule, (true));
        vm.startPrank(deployer);
        compliance.addModule(address(module));

        vm.expectEmit(address(compliance));
        emit ModuleInteraction(address(module), TestModule.blockModule.selector);
        compliance.callModuleFunction(callData, address(module));
        vm.stopPrank();

        assertFalse(module.moduleCheck(aliceWallet, bobWallet, 1, address(compliance)), "the module should now block");
    }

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

    /// @dev The module refuses the call, and the compliance passes the module's revert reason on unchanged.
    function test_callModuleFunction_RevertWhen_TheModuleCallReverts() public {
        NonPlugAndPlayModule module = new NonPlugAndPlayModule({ _acceptsCompliances: true });
        vm.prank(deployer);
        compliance.addModule(address(module));
        // `secondCompliance` is not bound to the module, so the module refuses a limit for it.
        bytes memory callData = abi.encodeCall(NonPlugAndPlayModule.setLimit, (address(secondCompliance), 1));

        vm.prank(deployer);
        vm.expectRevert(bytes("compliance not bound"));
        compliance.callModuleFunction(callData, address(module));
    }

    // ----- canTransfer -----

    function test_canTransfer_ReturnsTrue_WhenNoModuleIsBound() public view {
        assertTrue(compliance.canTransfer(aliceWallet, bobWallet, 1), "no module should block");
    }

    function test_canTransfer_ReturnsTrue_WhenEveryModuleAllows() public {
        _addTestModules(2);

        assertTrue(compliance.canTransfer(aliceWallet, bobWallet, 1), "both modules should allow");
    }

    function test_canTransfer_ReturnsFalse_WhenOneModuleBlocks() public {
        address[] memory modules = _addTestModules(2);
        vm.prank(deployer);
        compliance.callModuleFunction(abi.encodeCall(TestModule.blockModule, (true)), modules[1]);

        assertFalse(compliance.canTransfer(aliceWallet, bobWallet, 1), "the second module should block");
    }

    // ----- Helpers -----

    /// @dev Adds `_count` new TestModules to `compliance`, which allow every transfer until told otherwise.
    function _addTestModules(uint256 _count) private returns (address[] memory modules) {
        modules = new address[](_count);
        for (uint256 i = 0; i < _count; ++i) {
            modules[i] = address(_deployTestModule());
            vm.prank(deployer);
            compliance.addModule(modules[i]);
        }
    }

}
