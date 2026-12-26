module testbench;
    logic clk, rst;

    riscv_single_cycle islemci (.clk(clk), .rst(rst));

    always #5 clk = ~clk;

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, testbench);

        clk = 0;
        rst = 1;
        #12 rst = 0;
        #80;

        $display("x1=%0d x2=%0d x3=%0d x4=%0d",
                 islemci.yazmac_birimi.yazmaclar[1], islemci.yazmac_birimi.yazmaclar[2],
                 islemci.yazmac_birimi.yazmaclar[3], islemci.yazmac_birimi.yazmaclar[4]);
        $display("x5=%0d x6=%0d x7=%0d RAM[4]=%0d",
                 islemci.yazmac_birimi.yazmaclar[5], islemci.yazmac_birimi.yazmaclar[6],
                 islemci.yazmac_birimi.yazmaclar[7], islemci.veri_birimi.ram[1]);

        if (islemci.yazmac_birimi.yazmaclar[1] === 32'd10 &&
            islemci.yazmac_birimi.yazmaclar[2] === 32'd6  &&
            islemci.yazmac_birimi.yazmaclar[3] === 32'd16 &&
            islemci.yazmac_birimi.yazmaclar[4] === 32'd4  &&
            islemci.yazmac_birimi.yazmaclar[5] === 32'd16 &&
            islemci.yazmac_birimi.yazmaclar[6] === 32'd0  &&
            islemci.yazmac_birimi.yazmaclar[7] === 32'd20 &&
            islemci.veri_birimi.ram[1] === 32'd16)
            $display("TEST BASARILI");
        else
            $display("TEST HATALI");

        $finish;
    end
endmodule
