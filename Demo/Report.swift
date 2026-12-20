// Fictional engineering packet for simulator capture only.
func seedReport() {
    let file = docs.appendingPathComponent("Акт.pdf")
    let size = CGRect(x:0,y:0,width:600,height:842)
    let headings = ["Схема участка", "Акт № 17", "Черновик", "Журнал работ"]
    let details = ["План основания", "Освидетельствование скрытых работ", "Лист для проверки", "Контроль качества"]
    try? UIGraphicsPDFRenderer(bounds:size).writePDF(to:file) { context in
        for i in headings.indices {
            context.beginPage()
            let c = context.cgContext
            c.setFillColor(UIColor.white.cgColor)
            c.fill(size)
            let ink = UIColor(red:0.05,green:0.18,blue:0.31,alpha:1)
            func line(_ value:String, _ y:CGFloat, _ pt:CGFloat, bold:Bool = false) {
                (value as NSString).draw(at:CGPoint(x:42,y:y),withAttributes:[.font:UIFont.systemFont(ofSize:pt,weight:bold ? .bold : .regular),.foregroundColor:ink])
            }
            line("ПТО     /     КОРПУС  04",40,18,bold:true)
            c.setFillColor(ink.cgColor)
            c.fill(CGRect(x:42,y:83,width:516,height:3))
            line(headings[i],110,48,bold:true)
            line(details[i],181,24,bold:true)
            line("Объект   •   Насосная станция",249,23)
            line("Участок   •   Оси 1–3",290,23)
            line("Подготовка основания завершена.",350,24)
            line("Размеры соответствуют проекту.",392,24)
            c.setStrokeColor(ink.cgColor)
            for col in 0...4 {
                let x = 56 + CGFloat(col)*120
                c.stroke(CGRect(x:x,y:490,width:10,height:192))
                c.stroke(CGRect(x:x-7,y:568,width:24,height:24))
            }
            for y in [490,576,674] {
                c.stroke(CGRect(x:56,y:y,width:490,height:8))
            }
            line("Отдел технического контроля",750,18)
        }
    }
}
