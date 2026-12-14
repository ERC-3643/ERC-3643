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

import { TREXFactory } from "contracts/factory/TREXFactory.sol";
import { IAFactory } from "contracts/proxy/authority/IAFactory.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title IAFactoryTest
/// @notice Tests IAFactory, which deploys auxiliary implementation authorities for token suites.
/// @dev Starts from the suite of {TREXSuiteTest}. `setUp` deploys a TREXFactory and an IAFactory and plugs both into
///  the suite's reference authority, as {TREXImplementationAuthority.changeImplementationAuthority} needs. The
///  successful deployment of an authority is tested there, since only the reference authority may ask for one.
contract IAFactoryTest is TREXSuiteTest {

    IAFactory internal implementationAuthorityFactory;

    function setUp() public override {
        super.setUp();
        vm.startPrank(deployer);
        TREXFactory newFactory = new TREXFactory(address(trexImplementationAuthority), address(identityFactory));
        implementationAuthorityFactory = new IAFactory(address(newFactory));
        trexImplementationAuthority.setTREXFactory(address(newFactory));
        trexImplementationAuthority.setIAFactory(address(implementationAuthorityFactory));
        vm.stopPrank();
    }

    // ----- deployIA -----

    function test_deployIA_RevertWhen_SenderIsNotTheReferenceAuthority() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("only reference IA can deploy"));
        implementationAuthorityFactory.deployIA(address(token));
    }

    // ----- deployedByFactory -----

    function test_deployedByFactory_ReturnsFalse_ForAnAuthorityItDidNotDeploy() public view {
        assertFalse(
            implementationAuthorityFactory.deployedByFactory(address(trexImplementationAuthority)),
            "the reference authority was not deployed by the IAFactory"
        );
    }

}
