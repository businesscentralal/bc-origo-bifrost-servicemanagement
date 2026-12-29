namespace Origo.Bifrost.ServiceManagement.Test;

using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>
/// Setup mode (#94): Data.Records.Set writes the allocation and loaner fields for an approved source while setup mode is
/// active, and everything else stays as before. The scenarios are in "Svc Setup Mode Run ori".
/// </summary>
codeunit 97724 "Svc Setup Mode Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";

    [Test]
    procedure SetupMode_Allocation_WritesResourceGroupAndStatus()
    begin
        RunScenario('Allocation');
    end;

    [Test]
    procedure SetupMode_ActiveAllocation_RefusesAnotherResourceAndAllocateStillWorks()
    begin
        RunScenario('ActiveAllocation');
    end;

    [Test]
    [HandlerFunctions('LendConfirmHandler')]
    procedure SetupMode_Loaner_LendsAsBusinessCentralDoes()
    begin
        RunScenario('Loaner');
    end;

    [Test]
    procedure NoSetupMode_ExpiredAndUnapproved_RefusedAsBefore()
    begin
        RunScenario('Refused');
    end;

    [Test]
    procedure SetupMode_FieldAccessRows_StillClose()
    begin
        RunScenario('FieldAccess');
    end;

    [Test]
    procedure SetupMode_ContractChangeStatus_StaysClosed()
    begin
        RunScenario('ContractClosed');
    end;

    [Test]
    procedure SetupMode_ReleaseStatus_StaysClosed()
    begin
        RunScenario('ReleaseClosed');
    end;

    [Test]
    procedure SetupMode_PostedQuantitiesAndMarker_StayClosed()
    begin
        RunScenario('PostClosed');
    end;

    [Test]
    procedure SetupModeText_NamesTheScopeInBothLanguages()
    var
        SetupMode: Codeunit "Bifrost Setup Mode ori";
        English: TextBuilder;
        Icelandic: TextBuilder;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        English.AppendLine('Earlier line');
        SetupMode.OnCollectSetupModeScope(English);
        GlobalLanguage(1039);
        SetupMode.OnCollectSetupModeScope(Icelandic);
        GlobalLanguage(PreviousLanguage);
        Assert.IsTrue(English.ToText().StartsWith('Earlier line'), 'Earlier lines are kept.');
        Assert.IsTrue(English.ToText().Contains('Service management: setup mode also lets Data.Records.Set write'), English.ToText());
        Assert.IsTrue(Icelandic.ToText().Contains('Þjónustukerfið: uppsetningarhamur leyfir'), Icelandic.ToText());
    end;

    [ConfirmHandler]
    procedure LendConfirmHandler(Question: Text[1024]; var Reply: Boolean)
    begin
        Reply := true;
    end;

    local procedure RunScenario(ScenarioName: Text)
    var
        Runner: Codeunit "Svc Setup Mode Run ori";
        Succeeded: Boolean;
        Failure: Text;
    begin
        Runner.SaveSetup();
        Commit();
        Runner.Prepare(ScenarioName);
        Succeeded := Runner.Run();
        Failure := GetLastErrorText();
        Runner.RestoreSetup();
        Commit();
        if not Succeeded then
            Error(Failure);
    end;
}
