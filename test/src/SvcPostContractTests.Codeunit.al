namespace Origo.Bifrost.ServiceManagement.Test;

using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>Checks the public contracts, the commit statement and the bilingual catalogue texts.</summary>
codeunit 97745 "Svc Post Contract Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    RequiredTestIsolation = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Data: Codeunit "Svc Test Data ori";

    [Test]
    procedure Scenario_AC16_PostContract_HasAllChapters_AndCommits()
    begin
        CheckContract('Service.Order.Post', 'irreversible', true);
    end;

    [Test]
    procedure Scenario_AC16_PreviewContract_HasAllChapters_AndIsRead()
    begin
        CheckContract('Service.Order.PreviewPost', 'read', false);
    end;

    [Test]
    procedure Scenario_AC01_OrderPreview_Catalogue_Outbound()
    begin
        // Story #58 AC01 | Time: none | Risk: a Both direction is refused by the hosted read gate.
        Assert.AreEqual('Outbound', Data.TextValue(Data.HelpRow(true, 'Service.Order.PreviewPost', 1033), 'messageDirection'), 'Catalogue direction 1033.');
        Assert.AreEqual('Outbound', Data.TextValue(Data.HelpRow(true, 'Service.Order.PreviewPost', 1039), 'messageDirection'), 'Catalogue direction 1039.');
    end;

    [Test]
    procedure Scenario_AC02_OrderPreview_Contract_Outbound()
    begin
        // Story #58 AC02 | Time: none | Risk: the contract endpoint disagrees with the catalogue.
        Assert.AreEqual('Outbound', Data.TextValue(Data.HelpRow(false, 'Service.Order.PreviewPost', 1033), 'messageDirection'), 'Contract direction 1033.');
        Assert.AreEqual('Outbound', Data.TextValue(Data.HelpRow(false, 'Service.Order.PreviewPost', 1039), 'messageDirection'), 'Contract direction 1039.');
    end;

    [Test]
    procedure Scenario_AC03_OrderPreview_Contract_EffectRead()
    var
        Token: JsonToken;
    begin
        // Story #58 AC03 | Time: none | Risk: effect drifts from read.
        Data.HelpRow(false, 'Service.Order.PreviewPost', 1033).Get('effect', Token);
        Assert.AreEqual('read', Data.TextValue(Token.AsObject(), 'effect'), 'Effect 1033.');
        Data.HelpRow(false, 'Service.Order.PreviewPost', 1039).Get('effect', Token);
        Assert.AreEqual('read', Data.TextValue(Token.AsObject(), 'effect'), 'Effect 1039.');
    end;

    [Test]
    procedure Scenario_AC15_OrderPreview_Notes_NameDirection()
    var
        Token: JsonToken;
        Notes: Text;
    begin
        // Story #58 AC15 | Time: none | Risk: callers are not told about the direction change.
        Data.HelpRow(false, 'Service.Order.PreviewPost', 1033).Get('notes', Token);
        Token.WriteTo(Notes);
        Assert.IsTrue(Notes.Contains('direction Outbound'), 'Notes 1033 name the direction.');
        Data.HelpRow(false, 'Service.Order.PreviewPost', 1039).Get('notes', Token);
        Token.WriteTo(Notes);
        Assert.IsTrue(Notes.Contains('direction Outbound'), 'Notes 1039 name the direction.');
    end;

    [Test]
    procedure Scenario_81_AC1_OrderPreview_Errors_NothingToPost()
    var
        LanguageId: Integer;
    begin
        // Story #81 AC1 | Time: none | Risk: a caller handling the documented codes misses NothingToPreview. Help stays English at 1039.
        foreach LanguageId in LanguageIds() do begin
            Assert.AreEqual(1, Data.HelpErrorCount('Service.Order.PreviewPost', 'NothingToPreview', 'Qty. to Consume is zero on every line', LanguageId), 'NothingToPreview is documented once at ' + Format(LanguageId));
            Assert.AreEqual(1, Data.HelpErrorCount('Service.Order.PreviewPost', 'PreconditionFailed', 'There is nothing to post', LanguageId), 'The quantity pre-check stays documented at ' + Format(LanguageId));
            Assert.AreEqual(1, Data.HelpErrorCount('Service.Order.PreviewPost', 'PreconditionFailed', 'Omit Commit', LanguageId), 'The Omit Commit refusal stays documented at ' + Format(LanguageId));
            Assert.AreEqual(0, Data.HelpErrorCount('Service.Order.Post', 'NothingToPreview', '', LanguageId), 'Post never answers a preview code at ' + Format(LanguageId));
        end;
    end;

    local procedure LanguageIds() Result: List of [Integer]
    begin
        Result.Add(1033);
        Result.Add(1039);
    end;

    [Test]
    procedure Scenario_AC18_Catalogue_BothLanguages()
    var
        Discovery: Interface "Msg Discovery ori";
        English: Text;
        Icelandic: Text;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        Discovery := "Message Type ori"::"Service.Order.Post";
        GlobalLanguage(1033);
        English := Discovery.GetKeywords();
        GlobalLanguage(1039);
        Icelandic := Discovery.GetKeywords();
        GlobalLanguage(PreviousLanguage);
        Assert.IsTrue(English.Contains('post service order'), 'English keyword.');
        Assert.IsTrue(Icelandic.Contains('bóka þjónustupöntun'), 'Icelandic keyword.');
        Assert.IsTrue(Icelandic.Split(',').Count() >= English.Split(',').Count(), 'Icelandic keyword count.');
    end;

    local procedure CheckContract(TypeName: Text; Effect: Text; Commits: Boolean)
    var
        Request: JsonObject;
        Names: JsonArray;
        Response: JsonObject;
        Contract: JsonObject;
        Token: JsonToken;
        Chapters: List of [Text];
        Chapter: Text;
        Serialized: Text;
    begin
        Chapters := 'envelope|target|parameters|response|errors|effect|related|workflow|examples|overview|notes'.Split('|');
        Names.Add(TypeName);
        Request.Add('messageTypes', Names);
        Response := Data.Invoke("Message Type ori"::"Help.Implementation.Get", Request, '', 1033, true);
        Response.WriteTo(Serialized);
        Response.Get('result', Token);
        Token.AsArray().Get(0, Token);
        Contract := Token.AsObject();
        foreach Chapter in Chapters do
            Assert.IsTrue(Contract.Contains(Chapter), 'Missing contract chapter: ' + Chapter);
        Contract.Get('effect', Token);
        Assert.AreEqual(Effect, Data.TextValue(Token.AsObject(), 'effect'), 'Effect.');
        if Commits then begin
            Assert.IsTrue(Serialized.Contains('This call commits'), 'Commit is documented.');
            Assert.IsTrue(Serialized.Contains('expectedCount'), 'The count parameter is described.');
            Assert.IsTrue(Serialized.Contains('ConfirmationRequired'), 'ConfirmationRequired is described.');
            Assert.IsTrue(Serialized.Contains('ConfirmationMismatch'), 'ConfirmationMismatch is described.');
            Assert.IsTrue(Serialized.Contains('PermissionDenied'), 'PermissionDenied is described.');
        end;
        Assert.IsTrue(Serialized.Contains('PreconditionFailed'), 'PreconditionFailed is described.');
    end;
}
