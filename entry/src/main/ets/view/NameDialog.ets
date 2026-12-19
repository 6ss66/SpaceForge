/**
 * 空间造物局 - 通用命名/改名对话框（带校验反馈）
 */
@CustomDialog
export struct NameDialog {
  controller?: CustomDialogController;
  title: string = '新建方案';
  initial: string = '';
  hint: string = '给方案起个名字';
  /** 返回空串表示校验通过，否则返回错误提示 */
  validator: (value: string) => string = (value: string) => '';
  onSubmit: (value: string) => void = (value: string) => {};
  @State input: string = '';
  @State error: string = '';

  aboutToAppear(): void {
    this.input = this.initial;
  }

  build() {
    Column({ space: 12 }) {
      Text(this.title)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#2B2521')
        .width('100%')

      TextInput({ text: this.input, placeholder: this.hint })
        .maxLength(30)
        .height(44)
        .backgroundColor('#F2EEE7')
        .borderRadius(10)
        .placeholderColor('#9A9187')
        .onChange((value: string) => {
          this.input = value;
          this.error = '';
        })

      Text(this.error)
        .fontSize(12)
        .fontColor('#D9534F')
        .width('100%')
        .visibility(this.error.length > 0 ? Visibility.Visible : Visibility.None)

      Row({ space: 10 }) {
        Button('取消')
          .layoutWeight(1)
          .height(40)
          .backgroundColor('#EFEAE1')
          .fontColor('#5B534B')
          .onClick(() => {
            this.controller?.close();
          })
        Button('确定')
          .layoutWeight(1)
          .height(40)
          .backgroundColor('#C9975B')
          .fontColor('#FFFFFF')
          .onClick(() => {
            const err: string = this.validator(this.input);
            if (err.length > 0) {
              this.error = err;
              return;
            }
            this.controller?.close();
            this.onSubmit(this.input.trim());
          })
      }
      .width('100%')
    }
    .padding(20)
    .backgroundColor('#FFFFFF')
    .borderRadius(18)
  }
}
