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
import { ModuleProxy } from "contracts/compliance/modular/modules/ModuleProxy.sol";
import { TestModule } from "contracts/compliance/modular/modules/TestModule.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";
import { UpgradedTestModule } from "test/integration/mocks/UpgradedTestModule.sol";

/// @dev TestModule as modules are deployed in production: behind a ModuleProxy (ERC-1967, UUPS), initialized by the
///  proxy constructor. It covers the shared logic of AbstractModuleUpgradeable.
contract TestModuleTest is TREXSuiteTest {

    /// @dev Mirror IModule and IERC1967: solc 0.8.17 cannot emit an event through its interface name.
    event ComplianceBound(address indexed _compliance);
    event ComplianceUnbound(address indexed _compliance);
    event Upgraded(address indexed implementation);

    /// @dev Behind a ModuleProxy, owned by `deployer`.
    TestModule internal module;

    /// @dev Owned by `deployer`, with `module` bound.
    ModularCompliance internal compliance;

    function setUp() public override {
        super.setUp();
        vm.startPrank(deployer);
        TestModule implementation = new TestModule();
        module =
            TestModule(address(new ModuleProxy(address(implementation), abi.encodeCall(TestModule.initialize, ()))));
        vm.stopPrank();

        compliance = _deployModularCompliance();
        vm.prank(deployer);
        compliance.addModule(address(module));
    }

    // ----- initialize -----

    function test_initialize_MakesTheDeployerTheOwner() public view {
        assertEq(module.owner(), deployer, "owner");
    }

    function test_initialize_RevertWhen_AlreadyInitialized() public {
        vm.expectRevert(bytes("Initializable: contract is already initialized"));
        module.initialize();
    }

    // ----- Module description -----

    function test_description_NamesAPlugAndPlayModule() public view {
        assertEq(module.name(), "TestModule", "name");
        assertTrue(module.isPlugAndPlay(), "plug and play");
        assertTrue(module.canComplianceBind(address(compliance)), "accepts any compliance");
    }

    // ----- moduleCheck -----

    function test_moduleCheck_AllowsUntilTheComplianceBlocksTheModule() public {
        assertTrue(module.moduleCheck(aliceWallet, bobWallet, 1, address(compliance)), "allows by default");

        vm.prank(deployer);
        compliance.callModuleFunction(abi.encodeCall(TestModule.blockModule, (true)), address(module));

        assertFalse(module.moduleCheck(aliceWallet, bobWallet, 1, address(compliance)), "blocks once told to");
    }

    // ----- Compliance hooks -----

    /// @dev Every state-changing hook of the module is reserved to a bound compliance.
    function test_hooks_RevertWhen_SenderIsNotABoundCompliance() public {
        vm.startPrank(anotherWallet);
        vm.expectRevert(bytes("only bound compliance can call"));
        module.moduleTransferAction(aliceWallet, bobWallet, 1);

        vm.expectRevert(bytes("only bound compliance can call"));
        module.moduleMintAction(aliceWallet, 1);

        vm.expectRevert(bytes("only bound compliance can call"));
        module.moduleBurnAction(aliceWallet, 1);

        vm.expectRevert(bytes("only bound compliance can call"));
        module.doSomething(1);

        vm.expectRevert(bytes("only bound compliance can call"));
        module.blockModule(true);
        vm.stopPrank();
    }

    // ----- bindCompliance -----

    function test_bindCompliance_RevertWhen_ComplianceIsTheZeroAddress() public {
        vm.expectRevert(bytes("invalid argument - zero address"));
        module.bindCompliance(address(0));
    }

    function test_bindCompliance_RevertWhen_ComplianceIsAlreadyBound() public {
        vm.prank(address(compliance));
        vm.expectRevert(bytes("compliance already bound"));
        module.bindCompliance(address(compliance));
    }

    function test_bindCompliance_RevertWhen_SenderIsNotTheCompliance() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("only compliance contract can call"));
        module.bindCompliance(_unboundCompliance());
    }

    function test_bindCompliance_BindsTheCompliance() public {
        address newCompliance = _unboundCompliance();

        vm.expectEmit(address(module));
        emit ComplianceBound(newCompliance);
        vm.prank(newCompliance);
        module.bindCompliance(newCompliance);

        assertTrue(module.isComplianceBound(newCompliance), "bound");
    }

    // ----- unbindCompliance -----

    function test_unbindCompliance_RevertWhen_SenderIsNotABoundCompliance() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("only bound compliance can call"));
        module.unbindCompliance(anotherWallet);
    }

    function test_unbindCompliance_RevertWhen_ComplianceIsTheZeroAddress() public {
        vm.prank(address(compliance));
        vm.expectRevert(bytes("invalid argument - zero address"));
        module.unbindCompliance(address(0));
    }

    function test_unbindCompliance_RevertWhen_ABoundComplianceUnbindsAnotherOne() public {
        vm.prank(address(compliance));
        vm.expectRevert(bytes("only compliance contract can call"));
        module.unbindCompliance(anotherWallet);
    }

    function test_unbindCompliance_UnbindsTheCompliance_WhenTheComplianceRemovesTheModule() public {
        vm.expectEmit(address(module));
        emit ComplianceUnbound(address(compliance));
        vm.prank(deployer);
        compliance.removeModule(address(module));

        assertFalse(module.isComplianceBound(address(compliance)), "unbound");
    }

    // ----- upgradeTo -----

    function test_upgradeTo_RevertWhen_SenderIsNotTheOwner() public {
        UpgradedTestModule newImplementation = new UpgradedTestModule();

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        module.upgradeTo(address(newImplementation));
    }

    function test_upgradeTo_KeepsTheBoundCompliances() public {
        UpgradedTestModule newImplementation = new UpgradedTestModule();

        vm.expectEmit(address(module));
        emit Upgraded(address(newImplementation));
        vm.prank(deployer);
        module.upgradeTo(address(newImplementation));

        UpgradedTestModule upgradedModule = UpgradedTestModule(address(module));
        assertEq(upgradedModule.name(), "UpgradedTestModule", "new implementation");
        assertTrue(upgradedModule.isComplianceBound(address(compliance)), "compliance still bound");
        assertEq(upgradedModule.owner(), deployer, "owner kept");
    }

    // ----- onlyBoundCompliance -----

    function test_onlyBoundCompliance_ChecksTheComplianceInTheArguments() public {
        UpgradedTestModule newImplementation = new UpgradedTestModule();
        vm.prank(deployer);
        module.upgradeTo(address(newImplementation));
        UpgradedTestModule upgradedModule = UpgradedTestModule(address(module));

        upgradedModule.setLimit(address(compliance), 7);
        assertEq(upgradedModule.limitOf(address(compliance)), 7, "limit of the bound compliance");

        vm.expectRevert(bytes("compliance not bound"));
        upgradedModule.setLimit(anotherWallet, 7);
    }

    // ----- Helpers -----

    /// @dev Any contract address that is not bound to the module stands for a second compliance.
    function _unboundCompliance() private view returns (address) {
        return address(defaultCompliance);
    }

}
