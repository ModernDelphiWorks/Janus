{
  ------------------------------------------------------------------------------
  Janus ORM
  State-of-the-art Object-Relational Mapping (ORM) framework for Delphi.

  SPDX-License-Identifier: MIT
  Copyright (c) 2025-2026 Isaque Pinheiro

  Licensed under the MIT License.
  See the LICENSE file in the project root for full license information.
  ------------------------------------------------------------------------------
}

{ @abstract(Janus Framework.)
  @created(20 Jul 2016)
  @author(Isaque Pinheiro <isaquepsp@gmail.com>)
  @abstract(Website : http://www.Janus.com.br)
}

unit Janus.Bind;

interface

uses
  DB,
  Rtti,
  Classes,
  SysUtils,
  TypInfo,
  Variants,
  Types,
  Generics.Collections,
  /// orm
  Janus.Objects.Utils,
  Janus.Objects.Helper,
  Janus.Types.Nullable,
  DataEngine.FactoryInterfaces,
  MetaDbDiff.Rtti.Helper,
  MetaDbDiff.Mapping.Popular,
  MetaDbDiff.Mapping.Attributes,
  MetaDbDiff.Mapping.Exceptions,
  MetaDbDiff.Mapping.Classes;

type
  IBind = interface
    ['{8EAF6052-177E-4D4B-9E0A-386799C129FC}']
    procedure SetDataDictionary(const ADataSet: TDataSet;
      const AObject: TObject);
    procedure SetInternalInitFieldDefsObjectClass(const ADataSet: TDataSet;
      const AObject: TObject);
    procedure SetPropertyToField(const AObject: TObject;
      const ADataSet: TDataSet);
    procedure SetFieldToField(const AResultSet: IDBDataSet;
      const ADataSet: TDataSet);
    function GetFieldValue(const ADataSet: TDataSet;
      const AFieldName: String; const AFieldType: TFieldType): String;
    procedure SetFieldToProperty(const ADataSet: TDataSet;
      const AObject: TObject); overload;
    procedure SetFieldToProperty(const ADataSet: IDBDataSet;
      const AObject: TObject); overload;
    procedure SetFieldToPropertyClass(const LProperty: TRttiProperty;
      const AColumn: TColumnMapping; const AField: TField;
      const AObject: TObject);
  end;

  TBind = class(TInterfacedObject, IBind)
  private
  class var
    FInstance: IBind;
  private
    procedure _SetAggregateFieldDefsObjectClass(const ADataSet: TDataSet;
      const AObject: TObject);
    procedure _SetCalcFieldDefsObjectClass(const ADataSet: TDataSet;
      const AObject: TObject);
    procedure _FillDataSetField(const ASource, ATarget: TDataSet); overload;
    procedure _FillADTField(const AADTField: TADTField;
      const ATarget: TDataSet); overload;
    procedure _CreateFieldsNestedDataSet(const ADataSet: TDataSet;
      const AObject: TObject; const LColumn: TColumnMapping);
    procedure _SetFieldToProperty(const AField: TField;
      const AColumn: TColumnMapping; const AObject: TObject); overload;
    procedure _SetFieldToPropertyString(const LProperty: TRttiProperty;
      const AField: TField; const AObject: TObject);
    procedure _SetFieldToPropertyInteger(const LProperty: TRttiProperty;
      const AField: TField; const AObject: TObject);
    procedure _SetFieldToPropertyDouble(const LProperty: TRttiProperty;
      const AField: TField; const AObject: TObject);
    procedure _SetFieldToPropertyRecord(const LProperty: TRttiProperty;
      const AColumn: TColumnMapping; const LRttiType: TRttiType;
      const AField: TField; const AObject: TObject);
    procedure _SetFieldToPropertyEnumeration(const LProperty: TRttiProperty;
      const AColumn: TColumnMapping; const AField: TField;
      const AObject: TObject);
    procedure _FillADTField(const AADTField: TADTField;
      const AObject: TObject); overload;
    procedure _FillDataSetField(const ADataSet: TDataSet;
      const AObject: TObject); overload;
    procedure _AddReservedField(const ADataSet: TDataSet;
      const AFieldName: String);
  protected
    constructor Create;
  public
    { Public declarations }
    class function Instance: IBind;
    destructor Destroy; override;
    procedure SetDataDictionary(const ADataSet: TDataSet;
      const AObject: TObject);
    procedure SetInternalInitFieldDefsObjectClass(const ADataSet: TDataSet;
      const AObject: TObject);
    procedure SetPropertyToField(const AObject: TObject;
      const ADataSet: TDataSet);
    procedure SetFieldToField(const AResultSet: IDBDataSet;
      const ADataSet: TDataSet);
    function GetFieldValue(const ADataSet: TDataSet; const AFieldName: String;
      const AFieldType: TFieldType): String;
    procedure SetFieldToProperty(const ADataSet: TDataSet;
      const AObject: TObject); overload;
    procedure SetFieldToProperty(const ADataSet: IDBDataSet;
      const AObject: TObject); overload;
    procedure SetFieldToPropertyClass(const LProperty: TRttiProperty;
      const AColumn: TColumnMapping; const AField: TField;
      const AObject: TObject);
  end;

function Bind: IBind;

implementation

uses
  Janus.DataSet.Fields,
  Janus.DataSet.Consts,
  Janus.RTTI.Helper,
  Janus.Core.Consts,
  Janus.Types.Blob,
  MetaDbDiff.types.mapping,
  MetaDbDiff.mapping.explorer;


function Bind: IBind;
begin
  Result := TBind.Instance;
end;

{ TBind }

procedure TBind.SetPropertyToField(const AObject: TObject;
  const ADataSet: TDataSet);
var
  LColumn: TColumnMapping;
  LColumns: TColumnMappingList;
  LValue: Variant;
  LSameText: Boolean;
  LProperty: TRttiProperty;
  LObjectList: TObjectList<TObject>;
  LObject: TObject;
  LDataSet: TDataSet;
  LField: TField;
  LReadOnly: Boolean;
begin
  // Busca lista de columnas do mapeamento
  LColumns := TMappingExplorer.GetMappingColumn(AObject.ClassType);
  for LColumn in LColumns do
  begin
    LProperty := LColumn.ColumnProperty;
    LField := ADataSet.FieldByName(LColumn.ColumnName);
    // Possibilita popular o dado nos campos ReadOnly=True que sao JoinColumn.
    LReadOnly := LField.ReadOnly;
    LField.ReadOnly := False;
    try
      try
        case LProperty.PropertyType.TypeKind of
          tkEnumeration:
            begin
              LValue := LProperty.GetEnumToFieldValue(AObject, LColumn.FieldType).AsVariant;
              LSameText := (LField.Value = LValue);
              if not LSameText then
                LField.Value := LValue;
            end;
          tkClass:
            begin
              if not (LColumn.FieldType in [ftDataSet]) then
                Exit;
              case LField.DataType of
                ftDataSet:
                  begin
                    LDataSet := (LField as TDataSetField).NestedDataSet;
                    LDataSet.DisableControls;
                    try
                      if LProperty.IsList then
                      begin
                        LObjectList := TObjectList<TObject>(LProperty.GetValue(AObject).AsObject);
                        if LObjectList = nil then
                          Exit;
                        LDataSet.First;
                        while not LDataSet.Eof do
                          LDataSet.Delete;
                        for LObject in LObjectList do
                        begin
                          LDataSet.Append;
                          SetPropertyToField(LObject, LDataSet);
                          LDataSet.Post;
                        end;
                      end
                      else
                      begin
                        LObject := LProperty.GetNullableValue(AObject).AsObject;
                        if LObject = nil then
                          Exit;

                        LDataSet.Append;
                        SetPropertyToField(LObject, LDataSet);
                        LDataSet.Post;
                      end;
                    finally
                      LDataSet.First;
                      LDataSet.EnableControls;
                    end;
                  end;
              end;
            end
        else
          if LProperty.IsBlob then
          begin
            if ADataSet.FieldByName(LColumn.ColumnName).IsBlob then
              TBlobField(ADataSet.FieldByName(LColumn.ColumnName)).AsBytes
                := LProperty.GetValue(AObject).AsType<TBlob>.ToBytes
            else
              raise Exception.CreateFmt(cNOTFIELDTYPEBLOB,
                                       [ADataSet.FieldByName(LColumn.ColumnName).FieldName]);
          end
          else
          begin
            LValue := LProperty.GetNullableValue(AObject).AsVariant;
            LSameText := (ADataSet.FieldByName(LColumn.ColumnName).Value = LValue);
            if not LSameText then
              ADataSet.FieldByName(LColumn.ColumnName).Value := LValue;
          end;
        end;
      except
        on E: Exception do
          raise Exception.Create('Column : ' + LColumn.ColumnName
                                             + sLineBreak
                                             + E.Message);
      end;
    finally
      LField.ReadOnly := LReadOnly;
    end;
  end;
end;

constructor TBind.Create;
begin
end;

function TBind.GetFieldValue(const ADataSet: TDataSet;
  const AFieldName: String;
  const AFieldType: TFieldType): String;
begin
  case AFieldType of
    ftString, ftDate, ftTime, ftDateTime, ftTimeStamp:
      Result := QuotedStr(ADataSet.FieldByName(AFieldName).AsString);
    ftInteger, ftSmallint, ftWord:
      Result := ADataSet.FieldByName(AFieldName).AsString;
    else
      Result := ADataSet.FieldByName(AFieldName).AsString;
{
   ftUnknown: ;
   ftBoolean: ;
   ftFloat: ;
   ftCurrency: ;
   ftBCD: ;
   ftBytes: ;
   ftVarBytes: ;
   ftAutoInc: ;
   ftBlob: ;
   ftMemo: ;
   ftGraphic: ;
   ftFmtMemo: ;
   ftParadoxOle: ;
   ftDBaseOle: ;
   ftTypedBinary: ;
   ftCursor: ;
   ftFixedChar: ;
   ftWideString: ;
   ftLargeint: ;
   ftADT: ;
   ftArray: ;
   ftReference: ;
   ftDataSet: ;
   ftOraBlob: ;
   ftOraClob: ;
   ftVariant: ;
   ftInterface: ;
   ftIDispatch: ;
   ftGuid: ;
   ftFMTBcd: ;
   ftFixedWideChar: ;
   ftWideMemo: ;
   ftOraTimeStamp: ;
   ftOraInterval: ;
   ftLongWord: ;
   ftShortint: ;
   ftByte: ;
   ftExtended: ;
   ftConnection: ;
   ftParams: ;
   ftStream: ;
   ftTimeStampOffset: ;
   ftObject: ;
   ftSingle: ;
}
  end;
end;

procedure TBind._CreateFieldsNestedDataSet(const ADataSet: TDataSet;
  const AObject: TObject; const LColumn: TColumnMapping);
var
  LDataSet: TDataSet;
  LObject: TObject;
begin
  LDataSet := (ADataSet.FieldByName(LColumn.ColumnName) as TDataSetField).NestedDataSet;
  if LColumn.ColumnProperty.IsList then
  begin
    LObject := LColumn.ColumnProperty.GetObjectTheList;
    try
      SetInternalInitFieldDefsObjectClass(LDataSet, LObject);
    finally
      LObject.Free;
    end;
  end
  else
  begin
    LObject := LColumn.ColumnProperty.GetNullableValue(AObject).AsObject;
    SetInternalInitFieldDefsObjectClass(LDataSet, LObject);
  end;
end;

destructor TBind.Destroy;
begin
  inherited;
end;

class function TBind.Instance: IBind;
begin
   if not Assigned(FInstance) then
      FInstance := TBind.Create;
   Result := FInstance;
end;

procedure TBind._SetAggregateFieldDefsObjectClass(
  const ADataSet: TDataSet; const AObject: TObject);
var
  LRttiType: TRttiType;
  LAggregates: TArray<TCustomAttribute>;
  LAggregate: TCustomAttribute;
begin
  LRttiType := RttiSingleton.GetRttiType(AObject.ClassType);
  LAggregates := LRttiType.GetAggregateField;
  for LAggregate in LAggregates do
  begin
    TFieldSingleton
      .GetInstance
        .AddAggregateField(ADataSet,
                           AggregateField(LAggregate).FieldName,
                           AggregateField(LAggregate).Expression,
                           AggregateField(LAggregate).Alignment,
                           AggregateField(LAggregate).DisplayFormat);

  end;
end;

procedure TBind._SetCalcFieldDefsObjectClass(const ADataSet: TDataSet;
  const AObject: TObject);
var
  LCalcField: TCalcFieldMapping;
  LCalcFields: TCalcFieldMappingList;
  LDictionary: Dictionary;
  LFieldName: String;
begin
  LCalcFields := TMappingExplorer
                     .GetMappingCalcField(AObject.ClassType);
  if LCalcFields = nil then
    Exit;

  for LCalcField in LCalcFields do
  begin
    TFieldSingleton
      .GetInstance
        .AddCalcField(ADataSet,
                      LCalcField.FieldName,
                      LCalcField.FieldType,
                      LCalcField.Size);
    if not Assigned(TField(LCalcField.CalcProperty)) then
      Continue;
    LDictionary := LCalcField.CalcDictionary;
     if LDictionary = nil then
      Continue;

    LFieldName := LCalcField.FieldName;
    // DisplayLabel
    if Length(LDictionary.DisplayLabel) > 0 then
      ADataSet.FieldByName(LFieldName).DisplayLabel := LDictionary.DisplayLabel;

    // DisplayFormat
    if Length(LDictionary.DisplayFormat) > 0 then
      TDateField(ADataSet.FieldByName(LFieldName)).DisplayFormat := LDictionary.DisplayFormat;

    // EditMask
    if Length(LDictionary.EditMask) > 0 then
      ADataSet.FieldByName(LFieldName).EditMask := LDictionary.EditMask;

    // Alignment
    if LDictionary.Alignment in [taLeftJustify, taRightJustify, taCenter] then
      ADataSet.FieldByName(LFieldName).Alignment := LDictionary.Alignment;

    // Hidden the restriction
    if LCalcField.IsHidden then
      ADataSet.FieldByName(LFieldName).Visible := False;
  end;
end;

procedure TBind.SetDataDictionary(const ADataSet: TDataSet;
  const AObject: TObject);
var
  LColumn: TColumnMapping;
  LColumns: TColumnMappingList;
  LDictionary: Dictionary;
  LFieldName: String;
  LField: TField;
begin
  LColumns := TMappingExplorer
                  .GetMappingColumn(AObject.ClassType);
  if LColumns = nil then
    Exit;

  try
    for LColumn in LColumns do
    begin
      if not Assigned(TField(LColumn.ColumnProperty)) then
        Continue;
      LDictionary := LColumn.ColumnDictionary;
      if LDictionary = nil then
        Continue;

      LFieldName := LColumn.ColumnName;
      LField := ADataSet.FieldByName(LFieldName);
      // DisplayLabel
      if Length(LDictionary.DisplayLabel) > 0 then
        LField.DisplayLabel := LDictionary.DisplayLabel;

      // ConstraintErrorMessage
      if Length(LDictionary.ConstraintErrorMessage) > 0 then
        LField.ConstraintErrorMessage := LDictionary.ConstraintErrorMessage;

      // Origin
      if Length(LDictionary.Origin) > 0 then
        LField.Origin := LDictionary.Origin;

      // DisplayFormat
      if Length(LDictionary.DisplayFormat) > 0 then
        TNumericField(LField).DisplayFormat := LDictionary.DisplayFormat;

      // EditMask
      if Length(LDictionary.EditMask) > 0 then
        LField.EditMask := LDictionary.EditMask;

      // Alignment
      if LDictionary.Alignment in [taLeftJustify,taRightJustify,taCenter] then
        LField.Alignment := LDictionary.Alignment;

  //    // Origin
  //    LField.Origin := AObject.GetTable.Name + '.' + LFieldName;

      // DefaultExpression
      if Length(LDictionary.DefaultExpression) > 0 then
      begin
        LField.DefaultExpression := LDictionary.DefaultExpression;
        if LDictionary.DefaultExpression = 'Date' then
          LField.DefaultExpression := QuotedStr(DateToStr(Date))
        else
        if LDictionary.DefaultExpression = 'Now' then
         LField.DefaultExpression := QuotedStr(DateTimeToStr(Now));
      end;
    end;
  except
    on E: Exception do
    begin
      raise Exception.Create('Janus.Bind->SetDataDictionary()'
                            + sLineBreak
                            + sLineBreak
                            + 'Column: ' + LFieldName);
    end;
  end;
end;

procedure TBind.SetFieldToField(const AResultSet: IDBDataSet;
  const ADataSet: TDataSet);
var
  LFor: Integer;
  LFieldValue: Variant;
  LReadOnly: Boolean;
  LSource: TDataSet;
  LTarget: TDataSet;
  LADTField: TADTField;
  LField: TField;
begin
  try
    for LFor := 1 to ADataSet.Fields.Count -1 do
    begin
      LField := ADataSet.Fields[LFor];
      if LField.Tag > 0 then
        Continue;
      // A exclusao por NOME e PLURAL: alem do estado da linha, as duas colunas
      // de proveniencia. Nenhuma delas existe no IDBDataSet de origem, e o
      // acesso por FieldValues[<nome>] levanta excecao para coluna ausente.
      if (LField.FieldKind <> fkData) or
         (LField.FieldName = cInternalField) or
         (LField.FieldName = cRowTokenField) or
         (LField.FieldName = cOwnerTokenField) then
        Continue;

      LReadOnly := LField.ReadOnly;
      LField.ReadOnly := False;
      try
        if LField.IsBlob then
        begin
          LFieldValue := AResultSet.FieldValues[LField.FieldName];
          if LFieldValue = Null then
            Continue;
          case LField.DataType of
            ftMemo, ftWideMemo, ftFmtMemo:
              LField.AsString := LFieldValue;
            ftBlob, ftGraphic, ftOraBlob, ftOraClob:
              LField.AsBytes := LFieldValue;
          end;
        end
        else
        begin
          case LField.DataType of
            ftDataSet:
            begin
              case AResultSet.FieldByName(LField.FieldName).DataType of
                ftDataSet:
                  begin
                    LSource := (AResultSet.FieldByName(LField.FieldName) as TDataSetField).NestedDataSet;
                    LTarget := (LField as TDataSetField).NestedDataSet;
                    if (LSource <> nil) and (LTarget <> nil) then
                      _FillDataSetField(LSource, LTarget);
                  end;
                ftADT:
                  begin
                    LADTField := (AResultSet.FieldByName(LField.FieldName) as TADTField);
                    LTarget   := (LField as TDataSetField).NestedDataSet;
                    if (LTarget <> nil) and (LADTField <> nil) then
                      _FillADTField(LADTField, LTarget);
                  end;
  //                  ftVarBytes:
  //                    begin
  //                      Forma de tratar para o UniDAC, mas esta parado por enquanto.
  //                    end;
              end;
            end;
          else
            LField.Value := AResultSet.FieldValues[LField.FieldName];
          end
        end;
      finally
        LField.ReadOnly := LReadOnly;
      end;
    end;
  except
    on E: Exception do
    begin
      raise Exception.Create(E.Message);
    end;
  end;
end;

procedure TBind.SetInternalInitFieldDefsObjectClass(const ADataSet: TDataSet;
  const AObject: TObject);
var
  LColumn: TColumnMapping;
  LColumns: TColumnMappingList;
  LPrimaryKey: TPrimaryKeyMapping;
  LFor: Integer;
  LField: TField;
begin
  ADataSet.Close;
  ADataSet.FieldDefs.Clear;
  LColumns := TMappingExplorer.GetMappingColumn(AObject.ClassType);
  for LColumn in LColumns do
  begin
    if ADataSet.FindField(LColumn.ColumnName) = nil then
    begin
       TFieldSingleton.GetInstance.AddField(ADataSet,
                                            LColumn.ColumnName,
                                            LColumn.FieldType,
                                            LColumn.Precision,
                                            LColumn.Size);
    end;
    LField := ADataSet.FieldByName(LColumn.ColumnName);
    // Identificador de campo de tipo virtual: so recebe dado em cache
    if LColumn.IsVirtualData then
      LField.Tag := 9;

    // IsWritable
    if not LColumn.ColumnProperty.IsWritable then
      LField.ReadOnly := True;

    // IsJoinColumn
    if LColumn.IsJoinColumn then
      LField.ReadOnly := True;

    // NotNull the restriction
    if LColumn.IsNotNull then
      LField.Required := True;

    // Hidden the restriction
    if LColumn.IsHidden then
      LField.Visible := False;

    // IsPrimaryKey
	if LColumn.IsPrimaryKey then
	  LField.ProviderFlags := [pfInWhere, pfInKey];

    // Criar TFields de campos do tipo TDataSetField
    if LColumn.FieldType in [ftDataSet] then
      _CreateFieldsNestedDataSet(ADataSet, AObject, LColumn);
  end;
  // Trata AutoInc
  LPrimaryKey := TMappingExplorer.GetMappingPrimaryKey(AObject.ClassType);
  if LPrimaryKey <> nil then
  begin
    if LPrimaryKey.AutoIncrement then
    begin
      // The literal used to be spelled here and read, unnamed, three units
      // away. cAutoIncNotGenerated is that value under a name - see the note on
      // it in Janus.DataSet.Fields.
      for LFor := 0 to LPrimaryKey.Columns.Count -1 do
        ADataSet.FieldByName(LPrimaryKey.Columns[LFor]).DefaultExpression :=
          IntToStr(cAutoIncNotGenerated);
    end;
  end;
  // TField para controle interno ao Dataset
  TFieldSingleton.GetInstance.AddField(ADataSet, cInternalField, ftInteger);
  ADataSet.Fields[ADataSet.Fields.Count -1].DefaultExpression := '-1';
  ADataSet.Fields[ADataSet.Fields.Count -1].Visible := False;
  ADataSet.Fields[ADataSet.Fields.Count -1].Index   := 0;
  // Adiciona Fields Calcs
  _SetCalcFieldDefsObjectClass(ADataSet, AObject);
  // Adicionar Fields Aggregates
  _SetAggregateFieldDefsObjectClass(ADataSet, AObject);
  // TFields de PROVENIENCIA DA LINHA, criados por ULTIMO e deixados no FIM da
  // lista. A razao nao e que os copiadores aninhados escrevam sempre em
  // N + 1 - eles NAO escrevem: _FillADTField e o ramo ADT/Mongo de
  // _FillDataSetField copiam o campo N da origem para ATarget.Fields[N + 1],
  // mas o ramo comum de _FillDataSetField copia N para N. A razao e mais
  // forte e vale para os TRES lacos: todos sao limitados pelo FieldCount da
  // ORIGEM, de modo que uma coluna acrescentada no FIM do alvo nunca e
  // alcancada e e inocua. O que NAO seria inocuo e uma coluna interna posta
  // ANTES das mapeadas: quebraria o + 1 dos dois primeiros e desalinharia o
  // N para N do terceiro, e nenhuma assercao da suite notaria. Ver o
  // comentario de cRowTokenField em Janus.DataSet.Fields.
  _AddReservedField(ADataSet, cRowTokenField);
  _AddReservedField(ADataSet, cOwnerTokenField);
end;

/// <summary> Cria um dos TFields de PROVENIENCIA DA LINHA, recusando-se a
///  faze-lo em cima de uma coluna que a entidade ja mapeou com esse nome.
///  POR QUE A GUARDA. cRowTokenField e cOwnerTokenField sao NOMES RESERVADOS a
///  partir do momento em que passaram a ser criados aqui, e uma entidade que
///  mapeie uma coluna chamada ROWTOKEN ou OWNERTOKEN cairia dentro do
///  construtor do adapter com a mensagem MEDIDA "A component named RowToken
///  already exists" - que e do TComponent, nao do TDataSet, nao nomeia a
///  entidade e nao tem uma palavra sobre a reserva. As colunas MAPEADAS ja sao
///  criadas sob um FindField logo acima; aqui a resposta certa nao e reusar o
///  campo alheio - ele tem o tipo e o significado da entidade, e a cascata
///  escreveria por cima - e sim dizer ao autor do model o que renomear.
///  Medido por Test.Janus.AutoInc.Distribution
///  .EntityColumnNamedLikeAReservedOne_SaysWhichNameIsReserved. </summary>
procedure TBind._AddReservedField(const ADataSet: TDataSet;
  const AFieldName: String);
begin
  if ADataSet.FindField(AFieldName) <> nil then
    raise Exception.CreateFmt('The column name "%s" is RESERVED by Janus. ' +
      'It is the row-provenance column the CascadeAutoInc walk uses to tell ' +
      'which pending child row belongs to which master row, and it is ' +
      'created on every dataset the framework opens. Rename the mapped ' +
      'column of the entity - or its [Column] alias - to something else. ' +
      'The two reserved names are "%s" and "%s".',
      [AFieldName, cRowTokenField, cOwnerTokenField]);
  TFieldSingleton.GetInstance.AddField(ADataSet, AFieldName, ftInteger);
  ADataSet.FieldByName(AFieldName).Visible := False;
end;

procedure TBind._FillADTField(const AADTField: TADTField;
  const ATarget: TDataSet);
var
  LFor: Integer;
begin
  ATarget.Append;
  for LFor := 0 to AADTField.FieldCount -1 do
    ATarget.Fields[LFor + 1].Value := AADTField.Fields[LFor].Value;
  ATarget.Post;
end;

procedure TBind._FillDataSetField(const ASource, ATarget: TDataSet);
var
  LFor: Integer;
begin
  ASource.DisableControls;
  ASource.First;
  try
    while not ASource.Eof do
    begin
      ATarget.Append;
      // Usando Mongo com FireDAC o TField[0] tem o tipo TDataSet (TDataSetField)
      // e esse DataSet, vem com 1 TField do tipo TADTField, nesse caso o
      // tratamento especial.
      if ASource.Fields[0] is TADTField then
      begin
        for LFor := 0 to TADTField(ASource.Fields[0]).FieldCount -1 do
          ATarget.Fields[LFor + 1].Value := TADTField(ASource.Fields[0]).Fields[LFor].Value;
      end
      else
      begin
        for LFor := 0 to ASource.FieldCount -1 do
          ATarget.Fields[LFor].Value := ASource.Fields[LFor].Value;
      end;
      ATarget.Post;
      ASource.Next;
    end;
  finally
    ASource.EnableControls;
  end;
end;

procedure TBind.SetFieldToProperty(const ADataSet: IDBDataSet;
  const AObject: TObject);
var
  LColumn: TColumnMapping;
  LColumns: TColumnMappingList;
begin
  LColumns := TMappingExplorer.GetMappingColumn(AObject.ClassType);
  for LColumn in LColumns do
  begin
    if LColumn.IsVirtualData then
      Continue;
    if not LColumn.ColumnProperty.IsWritable then
      Continue;
    try
      _SetFieldToProperty(ADataSet.FieldByName(LColumn.ColumnName), LColumn, AObject);
    except
      on E: Exception do
        raise Exception.Create('Problem when binding column "' +
                               LColumn.ColumnName + '" - ' + E.Message);
    end;
  end;
end;

procedure TBind.SetFieldToPropertyClass(const LProperty: TRttiProperty;
  const AColumn: TColumnMapping; const AField: TField;
  const AObject: TObject);
var
  LSource: TDataSet;
  LObjectList: TObject;
  LObject: TObject;
  LADTField: TADTField;
begin
  if not (AColumn.FieldType in [ftDataSet]) then
    Exit;
  case AField.DataType of
    ftDataSet:
      begin
        LSource := (AField as TDataSetField).NestedDataSet;
        if LProperty.IsList then
        begin
          LObjectList := LProperty.GetNullableValue(AObject).AsObject;
          if LObjectList = nil then
            Exit;

          LObjectList.MethodCall('Clear', []);
          LSource.DisableControls;
          LSource.First;
          try
            while not LSource.Eof do
            begin
              LObject := LProperty.GetObjectTheList;
              _FillDataSetField(LSource, LObject);
              LObjectList.MethodCall('Add', [LObject]);
              LSource.Next;
            end;
          finally
            LSource.First;
            LSource.EnableControls;
          end;
        end
        else
        begin
          LObject := LProperty.GetNullableValue(AObject).AsObject;
          if LObject = nil then
            Exit;

          _FillDataSetField(LSource, LObject);
        end;
      end;
    ftADT:
      begin
        LObject := LProperty.GetNullableValue(AObject).AsObject;
        if LObject = nil then
          Exit;

        LADTField := (AField as TADTField);
        _FillADTField(LADTField, LObject);
      end;
  end;
end;

procedure TBind.SetFieldToProperty(const ADataSet: TDataSet;
  const AObject: TObject);
var
  LColumn: TColumnMapping;
  LColumns: TColumnMappingList;
begin
  LColumns := TMappingExplorer.GetMappingColumn(AObject.ClassType);
  for LColumn in LColumns do
  begin
    if LColumn.IsVirtualData then
      Continue;
    if not LColumn.ColumnProperty.IsWritable then
      Continue;
    try
      _SetFieldToProperty(ADataSet.FieldByName(LColumn.ColumnName), LColumn, AObject);
    except
      on E: Exception do
        raise Exception.CreateFmt('Problem when binding [%s->%s] (message: %s)',
                                  [ADataSet.Name, LColumn.ColumnName, E.Message]);
    end;
  end;
end;

function _NormalizeGuidString(const AField: TField): string;
begin
  Result := LowerCase(Trim(AField.AsString).Trim(['{', '}']));
end;

procedure TBind._SetFieldToPropertyString(const LProperty: TRttiProperty;
  const AField: TField; const AObject: TObject);
begin
  if TVarData(AField.Value).VType <= varNull then
    LProperty.SetValue(AObject, '')
  else
  begin
    if (AField.DataType = ftBytes) and (AField.Size = 16) then
      LProperty.SetValue(AObject, GUIDToString(TGUID.Create(AField.AsBytes, TEndian.Big)))
    else if AField.DataType = ftGuid then
      LProperty.SetValue(AObject, _NormalizeGuidString(AField))
    else
      LProperty.SetValue(AObject, AField.AsString);
  end;
end;

/// <summary> The ORDINAL branch of the field-to-property bind. Issue #324.
///
///  TField.AsInteger IS A Longint, AND THE DISPATCHER ABOVE ROUTES tkInt64
///  HERE. TLargeintField.GetAsInteger - read in the RTL source shipped with
///  Studio 37.0, and anchored by METHOD - fetches the value into a LargeInt
///  local and returns `Integer(L)`, a hard 32-bit truncation and not a
///  conversion that anything checks. So a 64-bit key wider than 32 bits arrives
///  in its own property truncated to its low 32 bits, silently. Measured
///  through the REST server's own INSERT and its own FindOne: a row written
///  with 9007199254740993 read back as 1 - and 9007199254740993 mod 2^32 IS 1.
///
///  THE DAMAGE IS NOT THE READ. TAppResourceBase.ParseUpdate hands the row it
///  read to TRESTObjectSet.Modify, which files it in FObjectState under
///  GenerateKey's rendering of its primary key. TRESTObjectSet.Update then
///  looks the EDITED object up under ITS key, and the two keys no longer spell
///  the same thing - so the entry is never found, no UPDATE is emitted, and the
///  master-detail sweep at the end of that method reads whatever is LEFT in
///  FObjectState as a detail row the caller removed and DELETES it. Measured at
///  the base commit, through the connection's own monitor:
///    SELECT ktbig.ktbig, ktbig.kttag FROM ktbig WHERE (ktbig.ktbig=9007199254740993)
///    DELETE FROM ktbig WHERE ktbig = :ktbig [ktbig=1]
///  and no UPDATE anywhere. A PUT answering 200 while deleting the row whose
///  key is the truncation of the one it was given.
///
///  ONLY tkInt64 CHANGES ROUTE, and the two labels that share this branch keep
///  theirs. tkInteger is a Longint already, and tkSet is not a number at all -
///  a set property is written from an ordinal whose meaning is its bit pattern,
///  and widening the TValue that carries it changes which cast the RTTI writer
///  performs. Neither has anything to gain here and both have something to
///  lose, so the guard names tkInt64 rather than excluding tkSet.
///
///  AND THAT NARROWNESS IS GROUPED BY ARGUMENT, NOT BY MEASUREMENT, WHICH HAS
///  TO BE SAID RATHER THAN LEFT TO BE DISCOVERED. Making the guard ALWAYS TRUE
///  - so that tkInteger and tkSet reach AsLargeInt as well - leaves every suite
///  that compiles this unit green.
///
///  "EVERY SUITE" IS A POPULATION AND IT WAS ENUMERATED, because an earlier
///  version of this sentence said "every" and then listed THREE. FIVE of the
///  seven test projects compile this unit and two do not, measured the same way
///  the mutation was - by whether dcc32 echoes a {$MESSAGE WARN} planted in
///  this routine: it echoes for Units, RESTHorse, RESTfulDriver, RESTMARS and
///  RESTOracle, and does not echo for LiveBindings or RESTWiRL.
///
///  Of those five, FOUR can carry a verdict: RESTHorse 149/0/0, Units 592/0/0,
///  RESTfulDriver 130/0/0 and RESTMARS 33/0/0, each with the tripwire echoed.
///  RESTOracle compiles the unit and cannot answer - its twelve clauses are
///  already errored at the base commit, so nothing there can die.
///
///  Nothing under Test\ tells the two apart. The guard is kept because it is
///  the conservative half of an untested pair and not because a clause defends
///  it; the clause that would defend it needs a SET-typed column mapping, which
///  no entity in this repository has and which is a piece of work of its own.
///
///  ONE MORE SURVIVOR, DECLARED AND JUDGED BENIGN. Inverting the ORDER of the
///  chain below - testing tkInt64 BEFORE the NULL test, so a NULL 64-bit field
///  reaches AsLargeInt instead of the zero arm - survives in all four suites
///  that can answer: 149/0/0, 592/0/0, 130/0/0 and 33/0/0, tripwire echoed each
///  time. It survives because the two paths agree:
///  TLargeintField.GetAsLargeint - read in the RTL source shipped with Studio
///  37.0, anchored by METHOD - is `if not GetValue(Result) then Result := 0`,
///  which is the same zero the arm it skipped would have written. So the order
///  carries no behaviour for tkInt64 and the survivor is the measurement
///  saying so, not a hole. The order is kept for shape: of the four sibling
///  _SetFieldToProperty* routines, the TWO that have a NULL arm at all -
///  _SetFieldToPropertyString and _SetFieldToPropertyDouble - both lead with
///  the same `VType <= varNull` test, and _SetFieldToPropertyRecord and
///  _SetFieldToPropertyEnumeration have no such arm to lead with. Two out of
///  two, not four out of four, and the sentence says which.
///
///  UInt64 IS tkInt64 TOO AND IT GETS NO BRANCH OF ITS OWN, WHICH IS A
///  MEASUREMENT AND NOT A PREFERENCE. It had one for the length of one commit:
///  an explicit `PropertyType.Handle = TypeInfo(UInt64)` arm passing
///  TValue.From<UInt64>, argued for on the grounds that an Int64 above
///  High(Int64) is negative and a cast to an unsigned property could trip a
///  range check. Mutation knocked that down twice over. Disabling the arm's
///  CONDITION - with a tripwire the compiler echoed - left the whole suite at
///  149/0/0: the line below writes a UInt64 property from a negative Int64 and
///  the value arrives with every bit intact. And the argument was wrong at the
///  root as well, because that cast is performed inside System.Rtti, whose
///  switches are not this project's to set.
///
///  Disabling the arm's BODY instead - AsLargeInt back to AsInteger inside it -
///  killed exactly one clause, so the arm WAS reached; it simply had nothing
///  the line below does not already do. What guards the unsigned case now is
///  that clause,
///  Test.Janus.Server.Resource.IntegerKeyWidth.UnsignedKeyAtTheSignedExtreme_MustReachItsUnsignedProperty,
///  which dies with this line.
///
///  IT WAS CALLED UnsignedKeyAboveHighInt64_MustRoundTripThroughTheFramework
///  UNTIL ISSUE #325, AND THE RENAME IS NOT COSMETIC. #325 turned the WRITE of
///  an unsigned key above High(Int64) into a named refusal, so the clause can
///  no longer ask the framework to write the row it then reads back: it writes
///  the row by hand and goes on asking the only question this line answers. The
///  READ is deliberately left alone by that refusal - Low(Int64) is a perfectly
///  legal value of a BIGINT column, whoever put it there.
///
///  AND THE CITATION WAS RE-MEASURED UNDER THE NEW NAME RATHER THAN JUST
///  RE-SPELLED, because a renamed anchor that nobody re-ran is a citation with
///  no evidence behind it. Turning this line's AsLargeInt back into AsInteger,
///  with a {$MESSAGE WARN} the compiler echoed in the same build, kills NINE
///  clauses of Janus.Tests.RESTHorse. The renamed one is among them, and so are
///  the two controls issue #325 added -
///  UnsignedKeyAboveHighInt64_TheLocalUpdateMustStillReachItsRow and
///  ...TheLocalDeleteMustStillReachItsRow - which reach this line through the
///  READ that fills the unsigned property before the update and the delete are
///  built. That is also why #325 could leave the lookup unguarded: the two
///  directions agree because BOTH of them pass through here. </summary>
procedure TBind._SetFieldToPropertyInteger(const LProperty: TRttiProperty;
  const AField: TField; const AObject: TObject);
begin
  if TVarData(AField.Value).VType <= varNull then
    LProperty.SetValue(AObject, 0)
  else if LProperty.PropertyType.TypeKind = tkInt64 then
    LProperty.SetValue(AObject, AField.AsLargeInt)
  else
    LProperty.SetValue(AObject, AField.AsInteger);
end;

procedure TBind._SetFieldToPropertyDouble(const LProperty: TRttiProperty;
  const AField: TField; const AObject: TObject);
begin
  if TVarData(AField.Value).VType <= varNull then
    LProperty.SetValue(AObject, 0)
  else if LProperty.PropertyType.Handle = TypeInfo(TDateTime) then
    // TDateTime
    LProperty.SetValue(AObject, StrToDateTime(AField.AsString))
  else if LProperty.PropertyType.Handle = TypeInfo(TDate) then
    // TDate
    LProperty.SetValue(AObject, StrToDate(AField.AsString))
  else if LProperty.PropertyType.Handle = TypeInfo(TTime) then
    // TTime
    LProperty.SetValue(AObject, StrToTime(AField.AsString))
  else
    LProperty.SetValue(AObject, AField.AsFloat);
end;

procedure TBind._SetFieldToPropertyRecord(const LProperty: TRttiProperty;
  const AColumn: TColumnMapping; const LRttiType: TRttiType;
  const AField: TField; const AObject: TObject);
var
  LBlobField: TBlob;
begin
  /// Nullable
  if LProperty.IsNullable then
  begin
    if (AField.DataType = ftGuid) and
       (LRttiType.Handle = TypeInfo(Nullable<String>)) and
       (not (TVarData(AField.Value).VType <= varNull)) then
      LProperty.SetValueNullable(AObject, LRttiType.Handle, _NormalizeGuidString(AField), False)
    else
      LProperty.SetValueNullable(AObject, LRttiType.Handle, AField.Value, False);
  end
  else if LProperty.IsBlob then
  begin
    if AField.IsBlob then
    begin
      if (not VarIsEmpty(AField.Value)) and (not VarIsNull(AField.Value)) then
      begin
        LBlobField := LProperty.GetValue(AObject).AsType<TBlob>;
        LBlobField.SetBytes(AField.AsBytes);
        LProperty.SetValue(AObject, TValue.From<TBlob>(LBlobField));
      end;
    end
    else
      raise Exception.CreateFmt('Column [%s] must have blob value', [AColumn.ColumnName]);
  end
  else
    LProperty.SetValueNullable(AObject, LProperty.PropertyType.Handle, AField.Value, False);
end;

procedure TBind._SetFieldToPropertyEnumeration(
  const LProperty: TRttiProperty; const AColumn: TColumnMapping;
  const AField: TField; const AObject: TObject);
begin
  case AColumn.FieldType of
    ftString, ftFixedChar:
      LProperty.SetValue(AObject, LProperty.GetEnumStringValue(AObject, AField.Value));
    ftInteger:
      LProperty.SetValue(AObject, LProperty.GetEnumIntegerValue(AObject, AField.Value));
    ftBoolean:
      begin
        if AField.Value = Null then
          Exit;
        LProperty.SetValue(AObject, TValue.From<Variant>(AField.Value).AsType<Boolean>);
      end;
  else
    raise Exception.Create(cENUMERATIONSTYPEERROR);
  end;
end;

procedure TBind._FillDataSetField(const ADataSet: TDataSet;
  const AObject: TObject);
var
  LColumn: TColumnMapping;
  LColumns: TColumnMappingList;
  LField: TField;
begin
  LColumns := TMappingExplorer.GetMappingColumn(AObject.ClassType);
  for LColumn in LColumns do
  begin
    if LColumn.IsVirtualData then
      Continue;
    if not LColumn.ColumnProperty.IsWritable then
      Continue;
    // Em Banco NoSQL a estrutura de campos pode ser diferente de uma
    // colecao para a outra, dessa forma antes de popular a propriedade da
    // classe, verifica-se se o nome dessa propriedade existe na colecao
    // de dados selecionada.
    LField := ADataSet.FieldList.Find(LColumn.ColumnName);
    if LField = nil then
      LField := ADataSet.FieldList.Find('Elem.' + LColumn.ColumnName);

    if LField = nil then
      Exit;
    _SetFieldToProperty(LField, LColumn, AObject);
  end;
end;

procedure TBind._FillADTField(const AADTField: TADTField;
  const AObject: TObject);
var
  LColumn: TColumnMapping;
  LColumns: TColumnMappingList;
begin
  LColumns := TMappingExplorer.GetMappingColumn(AObject.ClassType);
  for LColumn in LColumns do
  begin
    if not LColumn.ColumnProperty.IsWritable then
      Continue;
    // Em Banco NoSQL a estrutura de campos pode ser diferente de uma
    // colecao para a outra, dessa forma antes de popular a propriedade da
    // classe, verifica-se se o nome dessa propriedade existe na colecao
    // de dados selecionada.
    if AADTField.Fields.FindField(LColumn.ColumnName) <> nil then
      _SetFieldToProperty(AADTField.Fields.FieldByName(LColumn.ColumnName),
                         LColumn, AObject);
  end;
end;

procedure TBind._SetFieldToProperty(const AField: TField;
  const AColumn: TColumnMapping; const AObject: TObject);
var
  LRttiType: TRttiType;
  LProperty: TRttiProperty;
begin
  LProperty := AColumn.ColumnProperty;
  LRttiType := LProperty.PropertyType;
  case LRttiType.TypeKind of
    tkString, tkWString, tkUString, tkWChar, tkLString, tkChar:
      _SetFieldToPropertyString(LProperty, AField, AObject);
    tkInteger, tkSet, tkInt64:
      _SetFieldToPropertyInteger(LProperty, AField, AObject);
    tkFloat:
      _SetFieldToPropertyDouble(LProperty, AField, AObject);
    tkRecord:
      _SetFieldToPropertyRecord(LProperty, AColumn, LRttiType, AField, AObject);
    tkEnumeration:
      _SetFieldToPropertyEnumeration(LProperty, AColumn, AField, AObject);
    tkClass:
      SetFieldToPropertyClass(LProperty, AColumn, AField, AObject);
  end;
end;

end.
