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

/// @title TREXImplementationAuthorityTest
/// @notice Tests TREXImplementationAuthority, the contract every T-REX proxy asks for its implementation: how versions
///  are published and selected, and how a token suite moves to another authority.
/// @dev There are two kinds of authority:
///  - the reference authority publishes versions (a set of six implementations) and is the one the TREXFactory uses.
///    In the suite of {TREXSuiteTest}, `trexImplementationAuthority` is the reference authority, owned by `deployer`,
///    and serves version 4.0.0;
///  - an auxiliary authority belongs to one token suite: it copies ("fetches") versions from the reference authority,
///    which it finds through the TREXFactory. An IAFactory deploys auxiliary authorities for token owners.
contract TREXImplementationAuthorityTest is TREXSuiteTest {

    /// @dev Copies of the events of ITREXImplementationAuthority that the tests expect. Solidity 0.8.17 cannot emit an
    ///  event declared in another contract (`emit ITREXImplementationAuthority.Event` needs 0.8.21), so `vm.expectEmit`
    ///  is given these.
    event TREXVersionAdded(
        ITREXImplementationAuthority.Version indexed version, ITREXImplementationAuthority.TREXContracts indexed trex
    );
    event TREXVersionFetched(
        ITREXImplementationAuthority.Version indexed version, ITREXImplementationAuthority.TREXContracts indexed trex
    );
    event VersionUpdated(ITREXImplementationAuthority.Version indexed version);
    event TREXFactorySet(address indexed trexFactory);
    event IAFactorySet(address indexed iaFactory);
    event ImplementationAuthorityChanged(address indexed _token, address indexed _newImplementationAuthority);

    // ----- setTREXFactory -----

    function test_setTREXFactory_SetsTheFactory() public {
        TREXFactory newFactory = _deployFactoryOnTheSuiteAuthority();

        vm.expectEmit(address(trexImplementationAuthority));
        emit TREXFactorySet(address(newFactory));
        vm.prank(deployer);
        trexImplementationAuthority.setTREXFactory(address(newFactory));

        assertEq(trexImplementationAuthority.getTREXFactory(), address(newFactory), "TREX factory");
    }

    function test_setTREXFactory_RevertWhen_SenderIsNotTheOwner() public {
        TREXFactory newFactory = _deployFactoryOnTheSuiteAuthority();

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trexImplementationAuthority.setTREXFactory(address(newFactory));
    }

    function test_setTREXFactory_RevertWhen_FactoryUsesAnotherAuthority() public {
        vm.startPrank(deployer);
        TREXImplementationAuthority otherAuthority = new TREXImplementationAuthority(true, address(0), address(0));
        otherAuthority.addAndUseTREXVersion(_suiteVersion(), _implementations());
        TREXFactory otherFactory = new TREXFactory(address(otherAuthority), address(identityFactory));

        vm.expectRevert(bytes("only reference contract can call"));
        trexImplementationAuthority.setTREXFactory(address(otherFactory));
        vm.stopPrank();
    }

    // ----- setIAFactory -----

    /// @dev The reference authority accepts an IAFactory only once its TREXFactory is set.
    function test_setIAFactory_SetsTheIAFactory() public {
        TREXFactory newFactory = _deployFactoryOnTheSuiteAuthority();
        vm.startPrank(deployer);
        trexImplementationAuthority.setTREXFactory(address(newFactory));
        IAFactory implementationAuthorityFactory = new IAFactory(address(newFactory));

        vm.expectEmit(address(trexImplementationAuthority));
        emit IAFactorySet(address(implementationAuthorityFactory));
        trexImplementationAuthority.setIAFactory(address(implementationAuthorityFactory));
        vm.stopPrank();
    }

    function test_setIAFactory_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trexImplementationAuthority.setIAFactory(anotherWallet);
    }

    function test_setIAFactory_RevertWhen_CalledOnAnAuxiliaryAuthority() public {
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

    // ----- addTREXVersion -----

    function test_addTREXVersion_PublishesTheVersion() public {
        vm.expectEmit(address(trexImplementationAuthority));
        emit TREXVersionAdded(_unpublishedVersion(), _implementations());
        vm.prank(deployer);
        trexImplementationAuthority.addTREXVersion(_unpublishedVersion(), _implementations());

        ITREXImplementationAuthority.TREXContracts memory published =
            trexImplementationAuthority.getContracts(_unpublishedVersion());
        assertEq(published.tokenImplementation, address(tokenImplementation), "token implementation of the version");
    }

    function test_addTREXVersion_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trexImplementationAuthority.addTREXVersion(_unpublishedVersion(), _implementations());
    }

    function test_addTREXVersion_RevertWhen_CalledOnAnAuxiliaryAuthority() public {
        TREXImplementationAuthority auxiliaryAuthority = _deployAuxiliaryAuthority(_deployFactoryOnTheSuiteAuthority());

        vm.prank(deployer);
        vm.expectRevert(bytes("ONLY reference contract can add versions"));
        auxiliaryAuthority.addTREXVersion(_unpublishedVersion(), _implementations());
    }

    function test_addTREXVersion_RevertWhen_VersionAlreadyExists() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("version already exists"));
        trexImplementationAuthority.addTREXVersion(_suiteVersion(), _implementations());
    }

    function test_addTREXVersion_RevertWhen_AnImplementationIsTheZeroAddress() public {
        ITREXImplementationAuthority.TREXContracts memory implementations = _implementations();
        implementations.irsImplementation = address(0);

        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        trexImplementationAuthority.addTREXVersion(_unpublishedVersion(), implementations);
    }

    // ----- useTREXVersion -----

    function test_useTREXVersion_SwitchesTheCurrentVersion() public {
        vm.startPrank(deployer);
        trexImplementationAuthority.addTREXVersion(_unpublishedVersion(), _implementations());

        vm.expectEmit(address(trexImplementationAuthority));
        emit VersionUpdated(_unpublishedVersion());
        trexImplementationAuthority.useTREXVersion(_unpublishedVersion());
        vm.stopPrank();

        ITREXImplementationAuthority.Version memory currentVersion = trexImplementationAuthority.getCurrentVersion();
        assertEq(currentVersion.patch, _unpublishedVersion().patch, "patch number of the current version");
    }

    function test_useTREXVersion_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trexImplementationAuthority.useTREXVersion(_suiteVersion());
    }

    function test_useTREXVersion_RevertWhen_VersionIsAlreadyInUse() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("version already in use"));
        trexImplementationAuthority.useTREXVersion(_suiteVersion());
    }

    function test_useTREXVersion_RevertWhen_VersionDoesNotExist() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - non existing version"));
        trexImplementationAuthority.useTREXVersion(_unpublishedVersion());
    }

    // ----- fetchVersion -----

    function test_fetchVersion_CopiesTheImplementationsOfTheReferenceAuthority() public {
        TREXImplementationAuthority auxiliaryAuthority = _deployAuxiliaryAuthority(_deployFactoryOnTheSuiteAuthority());

        vm.expectEmit(address(auxiliaryAuthority));
        emit TREXVersionFetched(_suiteVersion(), _implementations());
        vm.prank(deployer);
        auxiliaryAuthority.fetchVersion(_suiteVersion());
    }

    function test_fetchVersion_RevertWhen_CalledOnTheReferenceAuthority() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("cannot call on reference contract"));
        trexImplementationAuthority.fetchVersion(_suiteVersion());
    }

    function test_fetchVersion_RevertWhen_VersionWasAlreadyFetched() public {
        TREXImplementationAuthority auxiliaryAuthority = _deployAuxiliaryAuthority(_deployFactoryOnTheSuiteAuthority());
        vm.startPrank(deployer);
        auxiliaryAuthority.fetchVersion(_suiteVersion());

        vm.expectRevert(bytes("version fetched already"));
        auxiliaryAuthority.fetchVersion(_suiteVersion());
        vm.stopPrank();
    }

    // ----- changeImplementationAuthority -----

    /// @dev Asked for the zero address, the reference authority has its IAFactory deploy a new auxiliary authority
    ///  for the suite. The IAFactory deploys with CREATE, so the new address is known in advance.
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
        assertTrue(implementationAuthorityFactory.deployedByFactory(expectedAuthority), "deployed by the IAFactory");
    }

    function test_changeImplementationAuthority_MovesTheSuiteBackToTheReferenceAuthority() public {
        TREXImplementationAuthority suiteAuthority = _moveSuiteToANewAuthority();

        vm.expectEmit(address(suiteAuthority));
        emit ImplementationAuthorityChanged(address(token), address(trexImplementationAuthority));
        vm.prank(deployer);
        suiteAuthority.changeImplementationAuthority(address(token), address(trexImplementationAuthority));

        _assertAuthorityOf(address(token), address(trexImplementationAuthority));
        _assertAuthorityOf(address(identityRegistry), address(trexImplementationAuthority));
        _assertAuthorityOf(address(identityRegistryStorage), address(trexImplementationAuthority));
    }

    /// @dev Several tokens can share one identity registry storage. If another token already moved the shared storage
    ///  elsewhere, the change leaves the storage where it is instead of failing.
    function test_changeImplementationAuthority_LeavesASharedStorageThatAlreadyMoved() public {
        TREXImplementationAuthority suiteAuthority = _moveSuiteToANewAuthority();
        // Move the storage back to the reference authority, as another token sharing it would have done.
        vm.prank(address(suiteAuthority));
        IProxy(address(identityRegistryStorage)).setImplementationAuthority(address(trexImplementationAuthority));

        vm.prank(deployer);
        suiteAuthority.changeImplementationAuthority(address(token), address(trexImplementationAuthority));

        _assertAuthorityOf(address(token), address(trexImplementationAuthority));
        _assertAuthorityOf(address(identityRegistryStorage), address(trexImplementationAuthority));
    }

    function test_changeImplementationAuthority_RevertWhen_TokenIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        trexImplementationAuthority.changeImplementationAuthority(address(0), anotherWallet);
    }

    function test_changeImplementationAuthority_RevertWhen_NewAuthorityIsZeroOnAnAuxiliaryAuthority() public {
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

    function test_changeImplementationAuthority_RevertWhen_NewAuthorityUsesAnotherVersion() public {
        (TREXFactory newFactory,) = _prepareSuiteForAuthorityChange();
        vm.startPrank(deployer);
        TREXImplementationAuthority otherAuthority =
            new TREXImplementationAuthority(true, address(newFactory), address(trexImplementationAuthority));
        otherAuthority.addAndUseTREXVersion(_unpublishedVersion(), _implementations());

        vm.expectRevert(bytes("version of new IA has to be the same as current IA"));
        trexImplementationAuthority.changeImplementationAuthority(address(token), address(otherAuthority));
        vm.stopPrank();
    }

    function test_changeImplementationAuthority_RevertWhen_NewAuthorityIsAnotherReferenceAuthority() public {
        (TREXFactory newFactory,) = _prepareSuiteForAuthorityChange();
        vm.startPrank(deployer);
        TREXImplementationAuthority otherAuthority =
            new TREXImplementationAuthority(true, address(newFactory), address(trexImplementationAuthority));
        otherAuthority.addAndUseTREXVersion(_suiteVersion(), _implementations());

        vm.expectRevert(bytes("new IA is NOT reference contract"));
        trexImplementationAuthority.changeImplementationAuthority(address(token), address(otherAuthority));
        vm.stopPrank();
    }

    function test_changeImplementationAuthority_RevertWhen_NewAuthorityWasNotDeployedByTheIAFactory() public {
        (TREXFactory newFactory,) = _prepareSuiteForAuthorityChange();
        TREXImplementationAuthority otherAuthority = _deployAuxiliaryAuthority(newFactory);
        vm.startPrank(deployer);
        otherAuthority.fetchVersion(_suiteVersion());
        otherAuthority.useTREXVersion(_suiteVersion());

        vm.expectRevert(bytes("invalid IA"));
        trexImplementationAuthority.changeImplementationAuthority(address(token), address(otherAuthority));
        vm.stopPrank();
    }

    // ----- Helpers -----

    /// @dev Version 4.0.1, which the suite's authority has not published.
    function _unpublishedVersion() private pure returns (ITREXImplementationAuthority.Version memory) {
        return _version(4, 0, 1);
    }

    /// @dev A TREXFactory on the suite's authority, owned by `deployer`.
    function _deployFactoryOnTheSuiteAuthority() private returns (TREXFactory newFactory) {
        vm.prank(deployer);
        newFactory = new TREXFactory(address(trexImplementationAuthority), address(identityFactory));
    }

    /// @dev An auxiliary authority owned by `deployer`, which finds the suite's reference authority through `_factory`.
    function _deployAuxiliaryAuthority(TREXFactory _factory)
        private
        returns (TREXImplementationAuthority auxiliaryAuthority)
    {
        vm.prank(deployer);
        auxiliaryAuthority =
            new TREXImplementationAuthority(false, address(_factory), address(trexImplementationAuthority));
    }

    /// @dev Prepares the suite for `changeImplementationAuthority`:
    ///  - the change moves every contract of the suite, so the token gets a ModularCompliance behind a proxy in place
    ///    of DefaultCompliance, which has no proxy;
    ///  - the reference authority gets a TREXFactory and an IAFactory, which it needs to deploy new authorities.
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

    /// @dev Moves the suite to a new auxiliary authority deployed by the IAFactory, and returns that authority.
    function _moveSuiteToANewAuthority() private returns (TREXImplementationAuthority suiteAuthority) {
        _prepareSuiteForAuthorityChange();
        vm.prank(deployer);
        trexImplementationAuthority.changeImplementationAuthority(address(token), address(0));
        suiteAuthority = TREXImplementationAuthority(IProxy(address(token)).getImplementationAuthority());
    }

    /// @dev Asserts that the proxy at `_proxy` reads its implementation from `_authority`.
    function _assertAuthorityOf(address _proxy, address _authority) private view {
        assertEq(IProxy(_proxy).getImplementationAuthority(), _authority, "implementation authority of the proxy");
    }

}
