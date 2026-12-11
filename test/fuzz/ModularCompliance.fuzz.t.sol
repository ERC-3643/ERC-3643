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

/// @title ModularComplianceFuzzTest
/// @notice Checks that the module list and the "bound" flags of a compliance describe the same set of at most 25
///  modules, whichever module is removed, and that a transfer is allowed exactly when no bound module blocks it.
/// @dev Each test takes random inputs from Forge and runs 2,000 times; `bound` maps a random input into the range the
///  property needs. Starts from the suite of {TREXSuiteTest}. The modules are TestModules, which allow every transfer
///  until the compliance tells them to block.
contract ModularComplianceFuzzTest is TREXSuiteTest {

    /// @dev A compliance accepts at most 25 modules.
    uint256 internal constant MAX_MODULES = 25;

    /// @dev Behind a proxy, owned by `deployer`, with no module at the start.
    ModularCompliance internal compliance;

    function setUp() public override {
        super.setUp();
        compliance = _deployModularComplianceProxy();
    }

    function testFuzz_removeModule_KeepsTheListAndTheBoundFlagsInStep(uint256 _count, uint256 _position) public {
        uint256 count = bound(_count, 1, MAX_MODULES);
        uint256 position = bound(_position, 0, count - 1);
        address[] memory modules = _addModules(count);

        vm.prank(deployer);
        compliance.removeModule(modules[position]);

        address[] memory boundModules = compliance.getModules();
        assertEq(boundModules.length, count - 1, "one module less");
        assertFalse(compliance.isModuleBound(modules[position]), "the removed module is unbound");
        assertEq(_occurrences(boundModules, modules[position]), 0, "the removed module is not listed");
        for (uint256 i = 0; i < count; ++i) {
            if (i != position) {
                assertTrue(compliance.isModuleBound(modules[i]), "the other modules stay bound");
                assertEq(_occurrences(boundModules, modules[i]), 1, "and listed once");
            }
        }
    }

    function testFuzz_addModule_RevertWhen_TwentyFiveModulesAreBound(uint256 _removedIndex) public {
        uint256 removedIndex = bound(_removedIndex, 0, MAX_MODULES - 1);
        address[] memory modules = _addModules(MAX_MODULES);
        TestModule extraModule = _deployTestModule();

        vm.prank(deployer);
        vm.expectRevert(bytes("cannot add more than 25 modules"));
        compliance.addModule(address(extraModule));

        // Removing any module frees one slot again.
        vm.startPrank(deployer);
        compliance.removeModule(modules[removedIndex]);
        compliance.addModule(address(extraModule));
        vm.stopPrank();
        assertEq(compliance.getModules().length, MAX_MODULES, "full again");
    }

    /// @dev `canTransfer` is true only when every bound module allows: one blocking module is enough to refuse.
    ///  Each bit of `_blockedMask` says whether the module at that index blocks: bit 0 for module 0, and so on.
    function testFuzz_canTransfer_IsFalseExactlyWhenAModuleBlocks(uint256 _count, uint256 _blockedMask) public {
        uint256 count = bound(_count, 0, 8);
        address[] memory modules = _addModules(count);
        bool anyBlocked;
        vm.startPrank(deployer);
        for (uint256 i = 0; i < count; ++i) {
            uint256 bitOfModule = (_blockedMask >> i) & 1;
            bool blocked = bitOfModule == 1;
            anyBlocked = anyBlocked || blocked;
            compliance.callModuleFunction(abi.encodeCall(TestModule.blockModule, (blocked)), modules[i]);
        }
        vm.stopPrank();

        assertEq(compliance.canTransfer(aliceWallet, bobWallet, 1), !anyBlocked, "canTransfer");
    }

    // ----- Helpers -----

    /// @dev Adds `_count` new TestModules to `compliance` and returns them in the order they were added.
    function _addModules(uint256 _count) private returns (address[] memory modules) {
        modules = new address[](_count);
        for (uint256 i = 0; i < _count; ++i) {
            modules[i] = address(_deployTestModule());
            vm.prank(deployer);
            compliance.addModule(modules[i]);
        }
    }

    /// @dev How many times `_module` is in `_list`.
    function _occurrences(address[] memory _list, address _module) private pure returns (uint256 count) {
        for (uint256 i = 0; i < _list.length; ++i) {
            if (_list[i] == _module) {
                ++count;
            }
        }
    }

}
