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

/// @title ModularCompliance property fuzzing
/// @notice The module list and the bound flags describe the same set of at most 25 modules, whichever module is
///         removed; and a transfer is allowed exactly when no bound module blocks it.
contract ModularComplianceFuzzTest is TREXSuiteTest {

    uint256 internal constant MAX_MODULES = 25;

    ModularCompliance internal compliance;

    function setUp() public override {
        super.setUp();
        compliance = _deployModularComplianceProxy();
    }

    function testFuzz_removeModule_KeepsTheListAndTheBoundFlagsInStep(uint256 _count, uint256 _position) public {
        _count = bound(_count, 1, MAX_MODULES);
        _position = bound(_position, 0, _count - 1);
        address[] memory modules = _addModules(_count);

        vm.prank(deployer);
        compliance.removeModule(modules[_position]);

        address[] memory boundModules = compliance.getModules();
        assertEq(boundModules.length, _count - 1, "one module less");
        assertFalse(compliance.isModuleBound(modules[_position]), "the removed module is unbound");
        assertEq(_occurrences(boundModules, modules[_position]), 0, "the removed module is not listed");
        for (uint256 i = 0; i < _count; ++i) {
            if (i == _position) continue;
            assertTrue(compliance.isModuleBound(modules[i]), "the other modules stay bound");
            assertEq(_occurrences(boundModules, modules[i]), 1, "and listed once");
        }
    }

    function testFuzz_addModule_RevertWhen_TwentyFiveModulesAreBound(uint256 _removedBeforehand) public {
        address[] memory modules = _addModules(MAX_MODULES);
        TestModule extraModule = _deployTestModule();

        vm.prank(deployer);
        vm.expectRevert(bytes("cannot add more than 25 modules"));
        compliance.addModule(address(extraModule));

        // Removing any module frees one slot again.
        vm.startPrank(deployer);
        compliance.removeModule(modules[bound(_removedBeforehand, 0, MAX_MODULES - 1)]);
        compliance.addModule(address(extraModule));
        vm.stopPrank();
        assertEq(compliance.getModules().length, MAX_MODULES, "full again");
    }

    /// @dev `canTransfer` is the conjunction of the module checks: it is false as soon as one bound module blocks.
    function testFuzz_canTransfer_IsFalseExactlyWhenAModuleBlocks(uint256 _count, uint256 _blockedMask) public {
        _count = bound(_count, 0, 8);
        address[] memory modules = _addModules(_count);
        bool anyBlocked;
        vm.startPrank(deployer);
        for (uint256 i = 0; i < _count; ++i) {
            bool blocked = (_blockedMask >> i) & 1 == 1;
            anyBlocked = anyBlocked || blocked;
            compliance.callModuleFunction(abi.encodeCall(TestModule.blockModule, (blocked)), modules[i]);
        }
        vm.stopPrank();

        assertEq(compliance.canTransfer(aliceWallet, bobWallet, 1), !anyBlocked, "canTransfer");
    }

    function _addModules(uint256 _count) private returns (address[] memory modules) {
        modules = new address[](_count);
        for (uint256 i = 0; i < _count; ++i) {
            modules[i] = address(_deployTestModule());
            vm.prank(deployer);
            compliance.addModule(modules[i]);
        }
    }

    function _occurrences(address[] memory _list, address _module) private pure returns (uint256 count) {
        for (uint256 i = 0; i < _list.length; ++i) {
            if (_list[i] == _module) ++count;
        }
    }

}
