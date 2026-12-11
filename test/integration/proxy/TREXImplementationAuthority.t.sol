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
import { TREXFactory } from "contracts/factory/TREXFactory.sol";
import { IAFactory } from "contracts/proxy/authority/IAFactory.sol";
import { ITREXImplementationAuthority } from "contracts/proxy/authority/ITREXImplementationAuthority.sol";
import { TREXImplementationAuthority } from "contracts/proxy/authority/TREXImplementationAuthority.sol";
import { IProxy } from "contracts/proxy/interface/IProxy.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

contract TREXImplementationAuthorityTest is TREXSuiteTest {

    /// @dev Mirror ITREXImplementationAuthority: solc 0.8.17 cannot emit an event through its interface name.
    event TREXVersionFetched(
        ITREXImplementationAuthority.Version indexed version, ITREXImplementationAuthority.TREXContracts indexed trex
    );
    event TREXFactorySet(address indexed trexFactory);
    event IAFactorySet(address indexed iaFactory);
    event ImplementationAuthorityChanged(address indexed _token, address indexed _newImplementationAuthority);

    // ----- setTREXFactory -----

    function test_setTREXFactory_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trexImplementationAuthority.setTREXFactory(address(0));
    }

    function test_setTREXFactory_RevertWhen_FactoryUsesAnotherAuthority() public {
        vm.startPrank(deployer);
        TREXImplementationAuthority otherAuthority = new TREXImplementationAuthority(true, address(0), address(0));
        otherAuthority.addAndUseTREXVersion(_version(4, 0, 0), _implementations());
        TREXFactory otherFactory = new TREXFactory(address(otherAuthority), address(identityFactory));

        vm.expectRevert(bytes("only reference contract can call"));
        trexImplementationAuthority.setTREXFactory(address(otherFactory));
        vm.stopPrank();
    }

    function test_setTREXFactory_SetsTheFactory() public {
        TREXFactory newFactory = _deployFactoryOnTheSuiteAuthority();

        vm.expectEmit(address(trexImplementationAuthority));
        emit TREXFactorySet(address(newFactory));
        vm.prank(deployer);
        trexImplementationAuthority.setTREXFactory(address(newFactory));

        assertEq(trexImplementationAuthority.getTREXFactory(), address(newFactory), "TREX factory");
    }

    // ----- setIAFactory -----

    function test_setIAFactory_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trexImplementationAuthority.setIAFactory(address(0));
    }

    function test_setIAFactory_SetsTheIAFactory() public {
        TREXFactory newFactory = _deployFactoryOnTheSuiteAuthority();
        vm.startPrank(deployer);
        trexImplementationAuthority.setTREXFactory(address(newFactory));
        TREXImplementationAuthority implementationAuthorityFactory =
            new TREXImplementationAuthority(true, address(0), address(0));

        vm.expectEmit(address(trexImplementationAuthority));
        emit IAFactorySet(address(implementationAuthorityFactory));
        trexImplementationAuthority.setIAFactory(address(implementationAuthorityFactory));
        vm.stopPrank();
    }

    function test_setIAFactory_RevertWhen_CalledOnANonReferenceContract() public {
        TREXImplementationAuthority auxiliaryAuthority = _deployAuxiliaryAuthority(_deployFactoryOnTheSuiteAuthority());

        vm.prank(deployer);
        vm.expectRevert(bytes("only reference contract can call"));
        auxiliaryAuthority.setIAFactory(anotherWallet);
    }

    // ----- getReferenceContract -----

    function test_getReferenceContract_ReturnsTheAuthorityOfTheFactory() public {
        TREXImplementationAuthority auxiliaryAuthority = _deployAuxiliaryAuthority(_deployFactoryOnTheSuiteAuthority());

        assertEq(auxiliaryAuthority.getReferenceContract(), address(trexImplementationAuthority), "reference contract");
    }

    // ----- fetchVersion -----

    function test_fetchVersion_RevertWhen_CalledOnTheReferenceContract() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("cannot call on reference contract"));
        trexImplementationAuthority.fetchVersion(_version(4, 0, 0));
    }

    function test_fetchVersion_RevertWhen_VersionWasAlreadyFetched() public {
        TREXImplementationAuthority auxiliaryAuthority = _deployAuxiliaryAuthority(_deployFactoryOnTheSuiteAuthority());
        vm.startPrank(deployer);
        auxiliaryAuthority.fetchVersion(_version(4, 0, 0));

        vm.expectRevert(bytes("version fetched already"));
        auxiliaryAuthority.fetchVersion(_version(4, 0, 0));
        vm.stopPrank();
    }

    function test_fetchVersion_StoresTheImplementationsOfTheReferenceContract() public {
        TREXImplementationAuthority auxiliaryAuthority = _deployAuxiliaryAuthority(_deployFactoryOnTheSuiteAuthority());

        vm.expectEmit(address(auxiliaryAuthority));
        emit TREXVersionFetched(_version(4, 0, 0), _implementations());
        vm.prank(deployer);
        auxiliaryAuthority.fetchVersion(_version(4, 0, 0));
    }

    // ----- addTREXVersion -----

    function test_addTREXVersion_RevertWhen_SenderIsNotTheOwner() public {
        ITREXImplementationAuthority.TREXContracts memory implementations = _implementations();
        implementations.irsImplementation = address(0);

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trexImplementationAuthority.addTREXVersion(_version(4, 0, 1), implementations);
    }

    function test_addTREXVersion_RevertWhen_CalledOnANonReferenceContract() public {
        TREXImplementationAuthority auxiliaryAuthority = _deployAuxiliaryAuthority(_deployFactoryOnTheSuiteAuthority());

        vm.prank(deployer);
        vm.expectRevert(bytes("ONLY reference contract can add versions"));
        auxiliaryAuthority.addTREXVersion(_version(4, 0, 0), _implementations());
    }

    function test_addTREXVersion_RevertWhen_VersionAlreadyExists() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("version already exists"));
        trexImplementationAuthority.addTREXVersion(_version(4, 0, 0), _implementations());
    }

    function test_addTREXVersion_RevertWhen_AnImplementationIsTheZeroAddress() public {
        ITREXImplementationAuthority.TREXContracts memory implementations = _implementations();
        implementations.irsImplementation = address(0);

        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        trexImplementationAuthority.addTREXVersion(_version(4, 0, 1), implementations);
    }

    // ----- useTREXVersion -----

    function test_useTREXVersion_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trexImplementationAuthority.useTREXVersion(_version(4, 0, 0));
    }

    function test_useTREXVersion_RevertWhen_VersionIsAlreadyInUse() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("version already in use"));
        trexImplementationAuthority.useTREXVersion(_version(4, 0, 0));
    }

    function test_useTREXVersion_RevertWhen_VersionDoesNotExist() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - non existing version"));
        trexImplementationAuthority.useTREXVersion(_version(4, 0, 1));
    }

    // ----- changeImplementationAuthority -----

    function test_changeImplementationAuthority_RevertWhen_TokenIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        trexImplementationAuthority.changeImplementationAuthority(address(0), anotherWallet);
    }

    function test_changeImplementationAuthority_RevertWhen_NewAuthorityIsZeroOnANonReferenceContract() public {
        TREXImplementationAuthority auxiliaryAuthority = _deployAuxiliaryAuthority(_deployFactoryOnTheSuiteAuthority());

        vm.prank(deployer);
        vm.expectRevert(bytes("only reference contract can deploy new IAs"));
        auxiliaryAuthority.changeImplementationAuthority(address(token), address(0));
    }

    function test_changeImplementationAuthority_RevertWhen_SenderDoesNotOwnEveryContractOfTheSuite() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("caller NOT owner of all contracts impacted"));
        trexImplementationAuthority.changeImplementationAuthority(address(token), address(0));
    }

    function test_changeImplementationAuthority_DeploysANewAuthority_WhenNewAuthorityIsZero() public {
        (, IAFactory implementationAuthorityFactory) = _prepareSuiteForAuthorityChange();
        address expectedAuthority = vm.computeCreateAddress(
            address(implementationAuthorityFactory), vm.getNonce(address(implementationAuthorityFactory))
        );

        vm.expectEmit(address(trexImplementationAuthority));
        emit ImplementationAuthorityChanged(address(token), expectedAuthority);
        vm.prank(deployer);
        trexImplementationAuthority.changeImplementationAuthority(address(token), address(0));

        assertEq(IProxy(address(token)).getImplementationAuthority(), expectedAuthority, "authority of the token");
    }

    function test_changeImplementationAuthority_RevertWhen_NewAuthorityUsesAnotherVersion() public {
        (TREXFactory newFactory,) = _prepareSuiteForAuthorityChange();
        vm.startPrank(deployer);
        TREXImplementationAuthority otherAuthority =
            new TREXImplementationAuthority(true, address(newFactory), address(trexImplementationAuthority));
        otherAuthority.addAndUseTREXVersion(_version(4, 0, 1), _implementations());

        vm.expectRevert(bytes("version of new IA has to be the same as current IA"));
        trexImplementationAuthority.changeImplementationAuthority(address(token), address(otherAuthority));
        vm.stopPrank();
    }

    function test_changeImplementationAuthority_RevertWhen_NewAuthorityIsAnotherReferenceContract() public {
        (TREXFactory newFactory,) = _prepareSuiteForAuthorityChange();
        vm.startPrank(deployer);
        TREXImplementationAuthority otherAuthority =
            new TREXImplementationAuthority(true, address(newFactory), address(trexImplementationAuthority));
        otherAuthority.addAndUseTREXVersion(_version(4, 0, 0), _implementations());

        vm.expectRevert(bytes("new IA is NOT reference contract"));
        trexImplementationAuthority.changeImplementationAuthority(address(token), address(otherAuthority));
        vm.stopPrank();
    }

    function test_changeImplementationAuthority_RevertWhen_NewAuthorityWasNotDeployedByTheIAFactory() public {
        (TREXFactory newFactory,) = _prepareSuiteForAuthorityChange();
        TREXImplementationAuthority otherAuthority = _deployAuxiliaryAuthority(newFactory);
        vm.startPrank(deployer);
        otherAuthority.fetchVersion(_version(4, 0, 0));
        otherAuthority.useTREXVersion(_version(4, 0, 0));

        vm.expectRevert(bytes("invalid IA"));
        trexImplementationAuthority.changeImplementationAuthority(address(token), address(otherAuthority));
        vm.stopPrank();
    }

    function test_changeImplementationAuthority_MovesTheSuiteBackToTheReferenceContract() public {
        _prepareSuiteForAuthorityChange();
        vm.startPrank(deployer);
        trexImplementationAuthority.changeImplementationAuthority(address(token), address(0));
        TREXImplementationAuthority tokenAuthority =
            TREXImplementationAuthority(IProxy(address(token)).getImplementationAuthority());

        vm.expectEmit(address(tokenAuthority));
        emit ImplementationAuthorityChanged(address(token), address(trexImplementationAuthority));
        tokenAuthority.changeImplementationAuthority(address(token), address(trexImplementationAuthority));
        vm.stopPrank();

        assertEq(
            IProxy(address(token)).getImplementationAuthority(),
            address(trexImplementationAuthority),
            "authority of the token"
        );
        assertEq(
            IProxy(address(identityRegistryStorage)).getImplementationAuthority(),
            address(trexImplementationAuthority),
            "authority of the identity registry storage"
        );
    }

    /// @dev The identity registry storage can be shared between tokens: once one token moved it, the authority change
    ///  of another token leaves it where it is.
    function test_changeImplementationAuthority_LeavesASharedStorageThatAlreadyMoved() public {
        _prepareSuiteForAuthorityChange();
        vm.prank(deployer);
        trexImplementationAuthority.changeImplementationAuthority(address(token), address(0));
        address tokenAuthority = IProxy(address(token)).getImplementationAuthority();

        // Hand the storage back to the reference contract alone, as another token sharing it would have done.
        vm.prank(tokenAuthority);
        IProxy(address(identityRegistryStorage)).setImplementationAuthority(address(trexImplementationAuthority));

        vm.prank(deployer);
        TREXImplementationAuthority(tokenAuthority)
            .changeImplementationAuthority(address(token), address(trexImplementationAuthority));

        assertEq(
            IProxy(address(token)).getImplementationAuthority(),
            address(trexImplementationAuthority),
            "authority of the token"
        );
    }

    // ----- IAFactory.deployIA -----

    function test_deployIA_RevertWhen_SenderIsNotTheReferenceContract() public {
        (, IAFactory implementationAuthorityFactory) = _prepareSuiteForAuthorityChange();

        vm.prank(deployer);
        vm.expectRevert(bytes("only reference IA can deploy"));
        implementationAuthorityFactory.deployIA(address(token));
    }

    // ----- Helpers -----

    /// @dev A TREXFactory on the suite's authority, owned by `deployer`.
    function _deployFactoryOnTheSuiteAuthority() private returns (TREXFactory newFactory) {
        vm.prank(deployer);
        newFactory = new TREXFactory(address(trexImplementationAuthority), address(identityFactory));
    }

    /// @dev A non-reference authority owned by `deployer` that reads its versions from the suite's authority through
    ///  `_factory`.
    function _deployAuxiliaryAuthority(TREXFactory _factory)
        private
        returns (TREXImplementationAuthority auxiliaryAuthority)
    {
        vm.prank(deployer);
        auxiliaryAuthority =
            new TREXImplementationAuthority(false, address(_factory), address(trexImplementationAuthority));
    }

    /// @dev Gives the token a proxied compliance (every contract of the suite must follow the authority), then plugs a
    ///  new TREXFactory and an IAFactory on the suite's authority.
    function _prepareSuiteForAuthorityChange()
        private
        returns (TREXFactory newFactory, IAFactory implementationAuthorityFactory)
    {
        ModularCompliance compliance = _deployModularComplianceProxy();
        newFactory = _deployFactoryOnTheSuiteAuthority();

        vm.startPrank(deployer);
        token.setCompliance(address(compliance));
        implementationAuthorityFactory = new IAFactory(address(newFactory));
        trexImplementationAuthority.setTREXFactory(address(newFactory));
        trexImplementationAuthority.setIAFactory(address(implementationAuthorityFactory));
        vm.stopPrank();
    }

}
