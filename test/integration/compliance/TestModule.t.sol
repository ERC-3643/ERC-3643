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

/// @title TestModuleTest
/// @notice Tests TestModule deployed the way modules are deployed in production, and through it the shared logic of
///  AbstractModuleUpgradeable: binding to compliances, the guards on module calls, and upgrades.
/// @dev The module sits behind a ModuleProxy (an ERC-1967 proxy whose upgrades the module itself authorizes, the UUPS
///  pattern), and the proxy constructor calls `initialize`. `setUp` deploys it as `deployer` and adds it to
///  `compliance`, which binds the module to that compliance.
contract TestModuleTest is TREXSuiteTest {

    /// @dev Copies of the events of IModule and IERC1967 that the tests expect. Solidity 0.8.17 cannot emit an event
    ///  declared in another contract (`emit IModule.Event` needs 0.8.21), so `vm.expectEmit` is given these.
    event ComplianceBound(address indexed _compliance);
    event ComplianceUnbound(address indexed _compliance);
    event Upgraded(address indexed implementation);

    /// @dev Behind a ModuleProxy, owned by `deployer`, bound to `compliance`.
    TestModule internal module;

    /// @dev Owned by `deployer`, with `module` added.
    ModularCompliance internal compliance;

    /// @dev A compliance that `module` is not bound to. The module never calls a compliance, so this is a plain
    ///  address.
    address internal otherCompliance = makeAddr("otherCompliance");

    function setUp() public override {
        super.setUp();
        vm.startPrank(deployer);
        TestModule implementation = new TestModule();
        bytes memory initializeCall = abi.encodeCall(TestModule.initialize, ());
        module = TestModule(address(new ModuleProxy(address(implementation), initializeCall)));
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

    // ----- name / isPlugAndPlay / canComplianceBind -----

    function test_name_ReturnsTestModule() public view {
        assertEq(module.name(), "TestModule", "name");
    }

    function test_isPlugAndPlay_ReturnsTrue() public view {
        assertTrue(module.isPlugAndPlay(), "TestModule should be plug and play");
    }

    function test_canComplianceBind_AcceptsAnyCompliance() public view {
        assertTrue(module.canComplianceBind(otherCompliance), "TestModule should accept any compliance");
    }

    // ----- moduleCheck -----

    function test_moduleCheck_AllowsUntilTheComplianceBlocksTheModule() public {
        assertTrue(module.moduleCheck(aliceWallet, bobWallet, 1, address(compliance)), "should allow by default");

        vm.prank(deployer);
        compliance.callModuleFunction(abi.encodeCall(TestModule.blockModule, (true)), address(module));

        assertFalse(module.moduleCheck(aliceWallet, bobWallet, 1, address(compliance)), "should block once told to");
    }

    // ----- onlyComplianceCall -----

    /// @dev Every function of the module that changes state is reserved to a bound compliance.
    function test_onlyComplianceCall_RevertWhen_SenderIsNotABoundCompliance() public {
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

    function test_bindCompliance_BindsTheCompliance() public {
        vm.expectEmit(address(module));
        emit ComplianceBound(otherCompliance);
        vm.prank(otherCompliance);
        module.bindCompliance(otherCompliance);

        assertTrue(module.isComplianceBound(otherCompliance), "the other compliance should be bound");
    }

    function test_bindCompliance_RevertWhen_ComplianceIsTheZeroAddress() public {
        vm.expectRevert(bytes("invalid argument - zero address"));
        module.bindCompliance(address(0));
    }

    function test_bindCompliance_RevertWhen_ComplianceIsAlreadyBound() public {
        vm.prank(address(compliance));
        vm.expectRevert(bytes("compliance already bound"));
        module.bindCompliance(address(compliance));
    }

    /// @dev A compliance binds itself: nobody else may bind it.
    function test_bindCompliance_RevertWhen_SenderIsNotTheCompliance() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("only compliance contract can call"));
        module.bindCompliance(otherCompliance);
    }

    // ----- unbindCompliance -----

    function test_unbindCompliance_UnbindsTheCompliance_WhenTheComplianceRemovesTheModule() public {
        vm.expectEmit(address(module));
        emit ComplianceUnbound(address(compliance));
        vm.prank(deployer);
        compliance.removeModule(address(module));

        assertFalse(module.isComplianceBound(address(compliance)), "the compliance should be unbound");
    }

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

    /// @dev A compliance unbinds itself: even a bound compliance may not unbind another one.
    function test_unbindCompliance_RevertWhen_ABoundComplianceUnbindsAnotherOne() public {
        vm.prank(address(compliance));
        vm.expectRevert(bytes("only compliance contract can call"));
        module.unbindCompliance(otherCompliance);
    }

    // ----- upgradeTo -----

    function test_upgradeTo_KeepsTheOwnerAndTheBoundCompliances() public {
        UpgradedTestModule newImplementation = new UpgradedTestModule();

        vm.expectEmit(address(module));
        emit Upgraded(address(newImplementation));
        vm.prank(deployer);
        module.upgradeTo(address(newImplementation));

        UpgradedTestModule upgradedModule = UpgradedTestModule(address(module));
        assertEq(upgradedModule.name(), "UpgradedTestModule", "the proxy should run the new implementation");
        assertTrue(upgradedModule.isComplianceBound(address(compliance)), "the compliance should still be bound");
        assertEq(upgradedModule.owner(), deployer, "the owner should be kept");
    }

    function test_upgradeTo_RevertWhen_SenderIsNotTheOwner() public {
        UpgradedTestModule newImplementation = new UpgradedTestModule();

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        module.upgradeTo(address(newImplementation));
    }

    // ----- onlyBoundCompliance -----

    /// @dev TestModule does not use `onlyBoundCompliance`, so the test upgrades it to UpgradedTestModule, whose
    ///  `setLimit` does.
    function test_onlyBoundCompliance_AcceptsOnlyABoundComplianceAsArgument() public {
        UpgradedTestModule newImplementation = new UpgradedTestModule();
        vm.prank(deployer);
        module.upgradeTo(address(newImplementation));
        UpgradedTestModule upgradedModule = UpgradedTestModule(address(module));

        upgradedModule.setLimit(address(compliance), 7);
        assertEq(upgradedModule.limitOf(address(compliance)), 7, "limit of the bound compliance");

        vm.expectRevert(bytes("compliance not bound"));
        upgradedModule.setLimit(otherCompliance, 7);
    }

}
