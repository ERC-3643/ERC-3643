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

import { AbstractModule } from "contracts/compliance/modular/modules/AbstractModule.sol";

/// @title NonPlugAndPlayModule
/// @notice A compliance module that is not plug and play, built on the non-upgradeable AbstractModule base.
/// @dev No module of the suite uses AbstractModule, and every module of the suite is plug and play. ModularCompliance
///  asks a module that is not plug and play whether it accepts the compliance before binding it, so this module takes
///  its answer as a constructor argument, to reach both outcomes. `setLimit` exercises `onlyBoundCompliance`. The
///  module allows every transfer and its hooks do nothing.
contract NonPlugAndPlayModule is AbstractModule {

    /// @dev The answer of {canComplianceBind}, for every compliance.
    bool internal immutable acceptsCompliances;

    /// @notice A setting per compliance: compliance address => limit. Only a bound compliance can have one.
    mapping(address => uint256) public limitOf;

    /// @param _acceptsCompliances Whether {canComplianceBind} accepts the compliances that ask.
    constructor(bool _acceptsCompliances) {
        acceptsCompliances = _acceptsCompliances;
    }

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

    /// @dev Gives the same answer to every compliance: the one set at deployment.
    function canComplianceBind(address) external view override returns (bool) {
        return acceptsCompliances;
    }

    /// @dev Always false: ModularCompliance must call {canComplianceBind} before binding this module.
    function isPlugAndPlay() external pure override returns (bool) {
        return false;
    }

    function name() external pure override returns (string memory) {
        return "NonPlugAndPlayModule";
    }

}
