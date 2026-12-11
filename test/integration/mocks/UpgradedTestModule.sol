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

import { AbstractModuleUpgradeable } from "contracts/compliance/modular/modules/AbstractModuleUpgradeable.sol";

/// @title UpgradedTestModule
/// @notice A second version of TestModule, for testing the UUPS upgrade of a module behind a ModuleProxy.
/// @dev An upgrade must keep the storage layout of the version it replaces. This contract therefore declares the two
///  mappings of TestModule first, in the same order, and only then adds `limitOf`. `setLimit` exercises the
///  `onlyBoundCompliance` modifier, which TestModule does not use. The module allows every transfer.
contract UpgradedTestModule is AbstractModuleUpgradeable {

    /// @dev TestModule's `_complianceData`: compliance address => value set by `doSomething`. Kept for the layout.
    mapping(address => uint256) internal complianceData;

    /// @dev TestModule's `_blockedTransfers`: compliance address => whether transfers are blocked. Kept for the layout.
    mapping(address => bool) internal blockedTransfers;

    /// @notice A setting per compliance: compliance address => limit. Only a bound compliance can have one.
    mapping(address => uint256) public limitOf;

    /// @notice Sets the limit of `_compliance`. Reverts with "compliance not bound" if `_compliance` is not bound.
    function setLimit(address _compliance, uint256 _limit) external onlyBoundCompliance(_compliance) {
        limitOf[_compliance] = _limit;
    }

    /// @dev Does nothing; only a bound compliance may call it.
    function moduleTransferAction(address, address, uint256) external override onlyComplianceCall { }

    /// @dev Does nothing; only a bound compliance may call it.
    function moduleMintAction(address, uint256) external override onlyComplianceCall { }

    /// @dev Does nothing; only a bound compliance may call it.
    function moduleBurnAction(address, uint256) external override onlyComplianceCall { }

    /// @dev Allows every transfer.
    function moduleCheck(address, address, uint256, address) external pure override returns (bool) {
        return true;
    }

    function canComplianceBind(address) external pure override returns (bool) {
        return true;
    }

    function isPlugAndPlay() external pure override returns (bool) {
        return true;
    }

    function name() external pure override returns (string memory) {
        return "UpgradedTestModule";
    }

}
