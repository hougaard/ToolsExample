codeunit 71100 "Agent Tools Example"
{
    SingleInstance = true;

    var
        CurrentWorkLoad: Record "AAI Workload Hgd";
        CurrentWorkType: Record "AAI Workload Type Hgd";
        ExcelBuffer: Record "Excel Buffer" temporary;
        FunctionCallDataContext: RecordRef;
        SpecialPermissionTables: Dictionary of [Integer, Boolean];
        SetForAllInThisSession: Boolean;
        CreatedDocumentNo: Text;
        FunctionCallDataContextSet: Boolean;
        ExcelSheetStarted: Boolean;
        BiggerContext: Option " ",Workload,GeneralAI;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Agent Tools Hgd", 'OnSetBiggerContent', '', true, true)]
    Local procedure SetBiggerContext(bc: Option " ",Workload,GeneralAI)
    begin
        BiggerContext := bc;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Agent Tools Hgd", 'OnSetCurrentWorkload', '', true, true)]
    local procedure SetCurrentWorkload(Workload: Record "AAI Workload Hgd"; WorkloadType: Record "AAI Workload Type Hgd")
    begin
        CurrentWorkLoad := Workload;
        CurrentWorkType := WorkloadType;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"AI Mgt. Hgd", OnToolCallEx, '', true, true)]
    local procedure OnToolCallEx(AI: Codeunit "AI Mgt. Hgd"; ToolName: Text; Parameters: JsonObject; var DataContext: RecordRef; var ToolResult: Text)
    var
        WorkRec: Record "AAI Agent Work Hgd";
        ToolRec: Record "Tool Designer Hgd";
        Link: Record "AAI Workload Link Hgd";
        DataContextIn: Guid;
    begin
        if DataContext.Number() <> 0 then
            DataContextIn := DataContext.Field(DataContext.SystemIdNo).Value;
        case ToolName of
            'create_new_sheet':
                ToolResult := CreateNewSheet();
            'update_cell':
                ToolResult := UpdateCell(Parameters);
            'save_sheet':
                ToolResult := SaveSheet(Parameters);
        end;
        if DataContext.Number <> 0 then
            if format(DataContext.Field(DataContext.SystemIdNo).Value) <> format(DataContextIn) then
                // We got a new data context
                case BiggerContext of
                    BiggerContext::GeneralAI:
                        begin
                            WorkRec.Init();
                            WorkRec.User := UserSecurityId();
                            WorkRec.Type := WorkRec.Type::Data;
                            WorkRec.OutputRecordId := DataContext.RecordId;
                            WorkRec."Last Action" := 'Create Record';
                            WorkRec.Name := GetTitleFromRecordRef(DataContext);
                            WorkRec.TableNo := DataContext.Number();
                            if not WorkRec.Insert() then
                                WorkRec.Modify();
                        end;
                    BiggerContext::Workload:
                        if not (DataContext.Number() in [DATABASE::"Sales Header", DATABASE::"Purchase Header", DATABASE::"Gen. Journal Line"]) then begin
                            Link.Init();
                            Link.WorkId := CurrentWorkLoad.Id;
                            Link.Type := Link.Type::Data;
                            Link."Document No." := copystr(GetCodeFromRecordRef(DataContext), 1, MaxStrLen(Link."Document No."));
                            Link.Description := GetTitleFromRecordRef(DataContext);
                            Link.Title := GetTitleFromRecordRef(DataContext);
                            if not Link.Insert() then
                                Link.Modify();
                        end;
                end;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"AI Mgt. Hgd", OnGetTools, '', true, true)]
    local procedure OnGetTools(var Tools: JsonArray; ForService: Boolean)
    var
        Tool: JsonObject;
    begin
        clear(Tool);
        Tool.Add('name', 'create_new_sheet');
        Tool.Add('description', 'Start a new empty Excel sheet. Call this before adding cells with update_cell. Any previous in-progress sheet is discarded.');
        if not ForService then
            Tool.Add('provider', 'Simple Agent Designer');
        Tool.add('input_schema', CreateNewSheetParameters());
        Tools.Add(Tool);

        clear(Tool);
        Tool.Add('name', 'update_cell');
        Tool.Add('description', 'Set the value of a cell in the current Excel sheet using A1 notation (e.g. A1, B3, AA10). Values starting with = are stored as Excel formulas (e.g. =SUM(A1:A10)); numeric strings are stored as numbers; everything else as text.');
        if not ForService then
            Tool.Add('provider', 'Simple Agent Designer');
        Tool.add('input_schema', UpdateCellParameters());
        Tools.Add(Tool);

        clear(Tool);
        Tool.Add('name', 'save_sheet');
        Tool.Add('description', 'Save the current Excel sheet to the Agent Work list as a downloadable .xlsx file with the given name.');
        if not ForService then
            Tool.Add('provider', 'Simple Agent Designer');
        Tool.add('input_schema', SaveSheetParameters());
        Tools.Add(Tool);
    end;

    local procedure ParmAsDate(Parameters: JsonObject; ParmName: Text): Date
    var
        T: JsonToken;
        D: Date;
    begin
        if Parameters.get(ParmName, T) then begin
            Evaluate(D, T.AsValue().AsText());
            exit(D);
        end else
            error('Missing required parameter %1', ParmName);
    end;

    local procedure ParmAsDecimal(Parameters: JsonObject; ParmName: Text): Decimal
    var
        T: JsonToken;
        D: Decimal;
    begin
        if Parameters.get(ParmName, T) then begin
            Evaluate(D, T.AsValue().AsText());
            exit(D);
        end else
            error('Missing required parameter %1', ParmName);
    end;

    local procedure ParmAsInteger(Parameters: JsonObject; ParmName: Text): Integer
    var
        T: JsonToken;
        D: Integer;
    begin
        if Parameters.get(ParmName, T) then
            exit(T.AsValue().AsInteger())
        else
            error('Missing required parameter %1', ParmName);
    end;

    local procedure ParmAsDateTime(Parameters: JsonObject; ParmName: Text): DateTime
    var
        T: JsonToken;
        D: Integer;
    begin
        if Parameters.get(ParmName, T) then
            exit(T.AsValue().AsDateTime())
        else
            error('Missing required parameter %1', ParmName);
    end;

    local procedure ParmAsBoolean(Parameters: JsonObject; ParmName: Text): Boolean
    var
        T: JsonToken;
        D: Boolean;
    begin
        if Parameters.get(ParmName, T) then
            exit(T.AsValue().AsBoolean())
        else
            error('Missing required parameter %1', ParmName);
    end;

    local procedure ParmAsText(Parameters: JsonObject; ParmName: Text): Text
    var
        T: JsonToken;
    begin
        if Parameters.get(ParmName, T) then
            exit(T.AsValue().AsText())
        else
            error('Missing required parameter %1', ParmName);
    end;

    local procedure ParmAsObject(Parameters: JsonObject; ParmName: Text): JsonObject
    var
        T: JsonToken;
    begin
        if Parameters.get(ParmName, T) then
            exit(T.AsObject())
        else
            error('Missing required parameter %1', ParmName);
    end;

#pragma warning disable AA0228
#pragma warning disable AA0137

    local procedure CreateParameter(Type: Text; Name: Text; Description: Text; Required: Boolean; var ParameterList: JsonObject; var RequiredList: JsonArray)
    var
        ParmObj: JsonObject;
        Parameter: JsonObject;
    begin
        Parameter.Add('type', Type);
        Parameter.Add('description', Description);
        ParameterList.Add(Name, Parameter);
        if Required then
            RequiredList.Add(Name);
    end;

    local procedure CreateNewSheetParameters(): JsonObject
    var
        Properties: JsonObject;
        Complete: JsonObject;
        Required: JsonArray;
    begin
        Complete.Add('type', 'object');
        Complete.Add('properties', Properties);
        Complete.Add('required', Required);
        exit(Complete);
    end;

    local procedure UpdateCellParameters(): JsonObject
    var
        Properties: JsonObject;
        Complete: JsonObject;
        Required: JsonArray;
    begin
        CreateParameter('string', 'cell', 'Cell reference in A1 notation (e.g. A1, B3, AA10)', true, Properties, Required);
        CreateParameter('string', 'value', 'Cell value as a string. Numeric strings are stored as numbers.', true, Properties, Required);
        Complete.Add('type', 'object');
        Complete.Add('properties', Properties);
        Complete.Add('required', Required);
        exit(Complete);
    end;

    local procedure SaveSheetParameters(): JsonObject
    var
        Properties: JsonObject;
        Complete: JsonObject;
        Required: JsonArray;
    begin
        CreateParameter('string', 'name', 'File name for the saved sheet (without extension)', true, Properties, Required);
        Complete.Add('type', 'object');
        Complete.Add('properties', Properties);
        Complete.Add('required', Required);
        exit(Complete);
    end;

    local procedure CreateNewSheet(): Text
    begin
        ExcelBuffer.Reset();
        ExcelBuffer.DeleteAll();
        ExcelSheetStarted := true;
        exit('New empty sheet ready. Use update_cell to add cells, then save_sheet to save.');
    end;

    local procedure UpdateCell(Parameters: JsonObject): Text
    var
        CellRef: Text;
        CellValue: Text;
        RowNo: Integer;
        ColNo: Integer;
        DecValue: Decimal;
    begin
        if not ExcelSheetStarted then
            CreateNewSheet();

        CellRef := ParmAsText(Parameters, 'cell');
        CellValue := ParmAsText(Parameters, 'value');

        if not ParseCellReference(CellRef, ColNo, RowNo) then
            exit('Failed, invalid cell reference: ' + CellRef);

        if ExcelBuffer.Get(RowNo, ColNo) then
            ExcelBuffer.Delete();

        ExcelBuffer.Init();
        ExcelBuffer.Validate("Row No.", RowNo);
        ExcelBuffer.Validate("Column No.", ColNo);
        if CellValue.StartsWith('=') then begin
            ExcelBuffer.Formula := CopyStr(CopyStr(CellValue, 2), 1, MaxStrLen(ExcelBuffer.Formula));
            ExcelBuffer."Cell Value as Text" := '';
            ExcelBuffer."Cell Type" := ExcelBuffer."Cell Type"::Number;
        end else begin
            ExcelBuffer."Cell Value as Text" := CopyStr(CellValue, 1, MaxStrLen(ExcelBuffer."Cell Value as Text"));
            if Evaluate(DecValue, CellValue) then
                ExcelBuffer."Cell Type" := ExcelBuffer."Cell Type"::Number
            else
                ExcelBuffer."Cell Type" := ExcelBuffer."Cell Type"::Text;
        end;
        ExcelBuffer.Insert();

        exit(StrSubstNo('Cell %1 set to %2', CellRef, CellValue));
    end;

    local procedure SaveSheet(Parameters: JsonObject): Text
    var
        WorkRec: Record "AAI Agent Work Hgd";
        TempBlob: Codeunit "Temp Blob";
        SheetName: Text;
        FileName: Text;
        OutS: OutStream;
        InS: InStream;
        TargetOutS: OutStream;
    begin
        if not ExcelSheetStarted then
            exit('Failed, no sheet has been started. Call create_new_sheet first.');
        if ExcelBuffer.IsEmpty() then
            exit('Failed, the current sheet is empty. Add cells with update_cell before saving.');

        SheetName := ParmAsText(Parameters, 'name');
        if SheetName = '' then
            SheetName := 'Sheet';

        FileName := SheetName + '.xlsx';

        TempBlob.CreateOutStream(OutS);
        ExcelBuffer.CreateNewBook(CopyStr(SheetName, 1, 250));
        ExcelBuffer.WriteSheet(CopyStr(SheetName, 1, 250), CompanyName(), UserId());
        ExcelBuffer.CloseBook();
        ExcelBuffer.SetFriendlyFilename(FileName);
        ExcelBuffer.SaveToStream(OutS, false);
        TempBlob.CreateInStream(InS);

        WorkRec.Init();
        WorkRec.User := UserSecurityId();
        WorkRec.Type := WorkRec.Type::Report;
        WorkRec.Name := CopyStr(FileName, 1, MaxStrLen(WorkRec.Name));
        WorkRec.Language := '';
        WorkRec."Last Action" := 'Excel sheet saved';
        WorkRec.OutputName := CopyStr(FileName, 1, MaxStrLen(WorkRec.OutputName));
        WorkRec.OutputFormat := WorkRec.OutputFormat::Excel;
        if not WorkRec.Insert() then
            WorkRec.Modify();
        WorkRec.OutputBinary.CreateOutStream(TargetOutS);
        CopyStream(TargetOutS, InS);
        WorkRec.Modify();

        ExcelBuffer.Reset();
        ExcelBuffer.DeleteAll();
        ExcelSheetStarted := false;

        exit(StrSubstNo('Sheet saved as %1 and added to the user''s Agent Work list for download.', FileName));
    end;

    local procedure ParseCellReference(CellRef: Text; var ColNo: Integer; var RowNo: Integer): Boolean
    var
        i: Integer;
        Ch: Char;
        ChTxt: Text[1];
        ColPart: Text;
        RowPart: Text;
        Upper: Text;
    begin
        ColNo := 0;
        RowNo := 0;
        Upper := CellRef.ToUpper().Trim();
        if Upper = '' then
            exit(false);

        for i := 1 to StrLen(Upper) do begin
            Ch := Upper[i];
            if (Ch >= 65) and (Ch <= 90) then begin
                if RowPart <> '' then
                    exit(false);
                ChTxt[1] := Ch;
                ColPart += ChTxt;
            end else
                if (Ch >= 48) and (Ch <= 57) then begin
                    ChTxt[1] := Ch;
                    RowPart += ChTxt;
                end else
                    exit(false);
        end;

        if (ColPart = '') or (RowPart = '') then
            exit(false);

        for i := 1 to StrLen(ColPart) do
            ColNo := ColNo * 26 + (ColPart[i] - 65 + 1);

        if not Evaluate(RowNo, RowPart) then
            exit(false);

        exit((ColNo > 0) and (RowNo > 0));
    end;

    local procedure UpdateWork(Type: Option "Action",Template; Name: Text[100]; Language: Code[10]; LastAction: Text)
    var
        WorkRec: Record "AAI Agent Work Hgd";
    begin
        WorkRec.Init();
        WorkRec.User := UserSecurityId();
        WorkRec.Type := Type;
        WorkRec.Name := Name;
        WorkRec."Last Action" := copystr(LastAction, 1, MaxStrLen(WorkRec."Last Action"));
        if not WorkRec.Insert() then
            WorkRec.Modify();
    end;

    local procedure GetTitleFromRecordRef(var DataContext: RecordRef): Text[100]
    var
        FR: FieldRef;
        i: Integer;
        Title: Text;
        SeenCode1: Boolean;
        SeenCode2: Boolean;
        SeenText: Boolean;
    begin
        for i := 1 to DataContext.FieldCount() do begin
            FR := DataContext.FieldIndex(i);
            case FR.Type of
                FR.Type::Code:
                    if not SeenCode1 then begin
                        SeenCode1 := true;
                        Title += ' ' + format(FR.Value);
                    end else
                        if not SeenCode2 then begin
                            SeenCode2 := true;
                            Title += ' ' + format(FR.Value);

                        end;
                FR.Type::Text:
                    if not SeenText then begin
                        SeenText := true;
                        Title += ' ' + format(FR.Value);
                    end;
            end;
            Title := Title.TrimEnd().TrimStart();
            if SeenCode1 and SeenText then
                exit(copystr(Title, 1, 100));
        end;
        exit(copystr(Title, 1, 100));
    end;

    local procedure GetCodeFromRecordRef(var DataContext: RecordRef): Text;
    var
        FR: FieldRef;
        i: Integer;
        Title: Text;
        SeenCode: Boolean;
        SeenText: Boolean;
    begin
        for i := 1 to DataContext.FieldCount() do begin
            FR := DataContext.FieldIndex(i);
            case FR.Type of
                FR.Type::Code:
                    exit(Format(FR.Value));
            end;
        end;
        exit('');
    end;

    local procedure GetTextFromRecordRef(var DataContext: RecordRef): Text
    var
        FR: FieldRef;
        i: Integer;
        Title: Text;
        SeenCode: Boolean;
        SeenText: Boolean;
    begin
        for i := 1 to DataContext.FieldCount() do begin
            FR := DataContext.FieldIndex(i);
            case FR.Type of
                FR.Type::Text:
                    exit(Format(FR.Value));
            end;
        end;
        exit('');
    end;

}