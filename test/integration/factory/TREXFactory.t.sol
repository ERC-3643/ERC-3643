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

import { Vm } from "@forge-std/Vm.sol";
import { IdFactory } from "@onchain-id/solidity/contracts/factory/IdFactory.sol";

import { TestModule } from "contracts/compliance/modular/modules/TestModule.sol";
import { ITREXFactory } from "contracts/factory/ITREXFactory.sol";
import { TREXImplementationAuthority } from "contracts/proxy/authority/TREXImplementationAuthority.sol";
import { Token } from "contracts/token/Token.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

contract TREXFactoryTest is TREXSuiteTest {

    /// @dev Mirror ITREXFactory, IIdFactory and Ownable: solc 0.8.17 cannot emit an event through its contract name.
    event TREXSuiteDeployed(
        address indexed _token, address _ir, address _irs, address _tir, address _ctr, address _mc, string indexed _salt
    );
    event Deployed(address indexed _addr);
    event TokenLinked(address indexed token, address indexed identity);
    event IdFactorySet(address _idFactory);
    event ImplementationAuthoritySet(address _implementationAuthority);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    string internal constant SALT = "salt";

    // ----- deployTREXSuite -----

    function test_deployTREXSuite_RevertWhen_SenderIsNotTheOwner() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_RevertWhen_SaltWasAlreadyUsed() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        vm.startPrank(deployer);
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);

        vm.expectRevert(bytes("token already deployed"));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
        vm.stopPrank();
    }

    function test_deployTREXSuite_RevertWhen_ClaimPatternIsNotValid() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        claimDetails.issuers = new address[](1);

        vm.prank(deployer);
        vm.expectRevert(bytes("claim pattern not valid"));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_RevertWhen_MoreThanFiveClaimIssuers() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        claimDetails.issuers = new address[](6);
        claimDetails.issuerClaims = new uint256[][](6);

        vm.prank(deployer);
        vm.expectRevert(bytes("max 5 claim issuers at deployment"));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_RevertWhen_MoreThanFiveClaimTopics() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        claimDetails.claimTopics = new uint256[](6);

        vm.prank(deployer);
        vm.expectRevert(bytes("max 5 claim topics at deployment"));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_RevertWhen_MoreThanFiveAgents() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        tokenDetails.irAgents = new address[](6);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(deployer);
        vm.expectRevert(bytes("max 5 agents at deployment"));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_RevertWhen_MoreThanThirtyComplianceModules() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        tokenDetails.complianceModules = new address[](31);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(deployer);
        vm.expectRevert(bytes("max 30 module actions at deployment"));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_RevertWhen_ComplianceSettingsOutnumberModules() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        tokenDetails.complianceSettings = new bytes[](1);
        tokenDetails.complianceSettings[0] = hex"00";
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(deployer);
        vm.expectRevert(bytes("invalid compliance pattern"));
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_DeploysANewSuite() public {
        TestModule countryAllowModule = _deployTestModule();
        uint256 demoTopic = uint256(keccak256("DEMO_TOPIC"));

        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(deployer);
        tokenDetails.irAgents = new address[](1);
        tokenDetails.irAgents[0] = aliceWallet;
        tokenDetails.tokenAgents = new address[](1);
        tokenDetails.tokenAgents[0] = bobWallet;
        tokenDetails.complianceModules = new address[](1);
        tokenDetails.complianceModules[0] = address(countryAllowModule);
        tokenDetails.complianceSettings = new bytes[](1);
        tokenDetails.complianceSettings[0] = abi.encodeCall(TestModule.doSomething, (42));

        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        claimDetails.claimTopics = _uintArray(demoTopic);
        claimDetails.issuers = new address[](1);
        claimDetails.issuers[0] = address(claimIssuerContract);
        claimDetails.issuerClaims = new uint256[][](1);
        claimDetails.issuerClaims[0] = _uintArray(demoTopic);

        // Only the emitter and the event are checked: the addresses depend on the CREATE2 deployments.
        vm.expectEmit(false, false, false, false, address(identityFactory));
        emit Deployed(address(0));
        vm.expectEmit(false, false, false, false, address(identityFactory));
        emit TokenLinked(address(0), address(0));
        vm.expectEmit(false, false, false, false, address(trexFactory));
        emit TREXSuiteDeployed(address(0), address(0), address(0), address(0), address(0), address(0), "");
        vm.prank(deployer);
        trexFactory.deployTREXSuite(SALT, tokenDetails, claimDetails);
    }

    /// @dev A contract the factory deploys with CREATE2 reverts in its constructor (here the token proxy, on 19
    ///  decimals): CREATE2 returns no contract and the factory reverts without data.
    function test_deployTREXSuite_RevertWhen_AContractOfTheSuiteFailsToDeploy() public {
        ITREXFactory.TokenDetails memory details = _defaultTokenDetails(deployer);
        details.decimals = 19;
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(deployer);
        vm.expectRevert(bytes(""));
        trexFactory.deployTREXSuite(SALT, details, claimDetails);
    }

    // ----- getToken -----

    function test_getToken_ReturnsTheTokenDeployedWithTheSalt() public {
        address deployedToken = _deploySuiteAndReadToken(_defaultTokenDetails(deployer));

        assertEq(trexFactory.getToken(SALT), deployedToken, "token deployed with the salt");
    }

    // ----- setImplementationAuthority -----

    function test_setImplementationAuthority_RevertWhen_AuthorityIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        trexFactory.setImplementationAuthority(address(0));
    }

    function test_setImplementationAuthority_RevertWhen_AuthorityHasNoImplementations() public {
        TREXImplementationAuthority emptyAuthority = new TREXImplementationAuthority(true, address(0), address(0));

        vm.prank(deployer);
        vm.expectRevert(bytes("invalid Implementation Authority"));
        trexFactory.setImplementationAuthority(address(emptyAuthority));
    }

    function test_setImplementationAuthority_SetsTheAuthority() public {
        vm.startPrank(deployer);
        TREXImplementationAuthority newAuthority = new TREXImplementationAuthority(true, address(0), address(0));
        newAuthority.addAndUseTREXVersion(_version(4, 0, 0), _implementations());

        vm.expectEmit(address(trexFactory));
        emit ImplementationAuthoritySet(address(newAuthority));
        trexFactory.setImplementationAuthority(address(newAuthority));
        vm.stopPrank();

        assertEq(trexFactory.getImplementationAuthority(), address(newAuthority), "implementation authority");
    }

    // ----- setIdFactory -----

    function test_setIdFactory_RevertWhen_IdFactoryIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        trexFactory.setIdFactory(address(0));
    }

    function test_setIdFactory_SetsTheIdFactory() public {
        vm.startPrank(deployer);
        IdFactory newIdFactory = new IdFactory(address(identityImplementationAuthority));

        vm.expectEmit(address(trexFactory));
        emit IdFactorySet(address(newIdFactory));
        trexFactory.setIdFactory(address(newIdFactory));
        vm.stopPrank();

        assertEq(trexFactory.getIdFactory(), address(newIdFactory), "id factory");
    }

    // ----- recoverContractOwnership -----

    function test_recoverContractOwnership_RevertWhen_SenderIsNotTheOwner() public {
        address deployedToken = _deploySuiteAndReadToken(_defaultTokenDetails(deployer));

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trexFactory.recoverContractOwnership(deployedToken, aliceWallet);
    }

    function test_recoverContractOwnership_TransfersOwnership_WhenTheFactoryOwnsTheContract() public {
        address deployedToken = _deploySuiteAndReadToken(_defaultTokenDetails(address(trexFactory)));

        vm.expectEmit(deployedToken);
        emit OwnershipTransferred(address(trexFactory), aliceWallet);
        vm.prank(deployer);
        trexFactory.recoverContractOwnership(deployedToken, aliceWallet);

        assertEq(Token(deployedToken).owner(), aliceWallet, "owner of the token");
    }

    // ----- Helpers -----

    function _defaultTokenDetails(address _owner) private pure returns (ITREXFactory.TokenDetails memory) {
        return _tokenDetails(_owner, "Token name", "SYM");
    }

    /// @dev Deploys a suite with SALT as `deployer` and returns the token address that TREXSuiteDeployed reports.
    function _deploySuiteAndReadToken(ITREXFactory.TokenDetails memory _details)
        private
        returns (address deployedToken)
    {
        vm.recordLogs();
        vm.prank(deployer);
        trexFactory.deployTREXSuite(SALT, _details, _noClaims());

        Vm.Log[] memory logs = vm.getRecordedLogs();
        for (uint256 i = 0; i < logs.length; ++i) {
            if (logs[i].emitter == address(trexFactory) && logs[i].topics[0] == TREXSuiteDeployed.selector) {
                return address(uint160(uint256(logs[i].topics[1])));
            }
        }
        revert("TREXSuiteDeployed not emitted");
    }

}
