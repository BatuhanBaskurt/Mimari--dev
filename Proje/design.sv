module program_counter (
    input  logic        clk, rst, pc_src,
    input  logic [31:0] anlik_deger,
    output logic [31:0] pc
);
    always_ff @(posedge clk or posedge rst) begin
        if (rst)         pc <= 32'd0;
        else if (pc_src) pc <= pc + anlik_deger;
        else             pc <= pc + 32'd4;
    end
endmodule

module komut_bellegi (
    input  logic [31:0] adres,
    output logic [31:0] komut
);
    logic [31:0] rom [0:255];

    initial $readmemh("program.mem", rom);

    assign komut = rom[adres[9:2]];
endmodule

module yazmac_obegi (
    input  logic        clk, rst, yazmac_yaz,
    input  logic [4:0]  okuma_adresi1, okuma_adresi2, yazma_adresi,
    input  logic [31:0] yazma_verisi,
    output logic [31:0] okunan_veri1, okunan_veri2
);
    logic [31:0] yazmaclar [0:31];

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            for (int sira = 0; sira < 32; sira++) yazmaclar[sira] <= 32'd0;
        end else if (yazmac_yaz && yazma_adresi != 5'd0) begin
            yazmaclar[yazma_adresi] <= yazma_verisi;
        end
    end

    assign okunan_veri1 = (okuma_adresi1 == 5'd0) ? 32'd0 : yazmaclar[okuma_adresi1];
    assign okunan_veri2 = (okuma_adresi2 == 5'd0) ? 32'd0 : yazmaclar[okuma_adresi2];
endmodule

module anlik_uretici (
    input  logic [31:0] komut,
    output logic [31:0] anlik_deger
);
    logic [31:0] i_tipi, s_tipi, b_tipi;

    assign i_tipi = {{20{komut[31]}}, komut[31:20]};
    assign s_tipi = {{20{komut[31]}}, komut[31:25], komut[11:7]};
    assign b_tipi = {{19{komut[31]}}, komut[31], komut[7], komut[30:25], komut[11:8], 1'b0};

    assign anlik_deger = (komut[6:0] == 7'b0100011) ? s_tipi :
                     (komut[6:0] == 7'b1100011) ? b_tipi : i_tipi;
endmodule

module kontrol_birimi (
    input  logic [6:0] opcode,
    input  logic [2:0] funct3,
    input  logic       funct7_5,
    output logic       yazmac_yaz, alu_sabit_sec, bellek_oku, bellek_yaz, sonuc_sec, dallanma,
    output logic [2:0] alu_islemi
);
    always_comb begin
        yazmac_yaz   = 1'b0;
        alu_sabit_sec     = 1'b0;
        bellek_oku    = 1'b0;
        bellek_yaz   = 1'b0;
        sonuc_sec  = 1'b0;
        dallanma      = 1'b0;
        alu_islemi = 3'b000;

        case (opcode)
            7'b0110011: begin
                yazmac_yaz = 1'b1;
                case (funct3)
                    3'b000:  alu_islemi = funct7_5 ? 3'b001 : 3'b000;
                    3'b111:  alu_islemi = 3'b010;
                    3'b110:  alu_islemi = 3'b011;
                    default: yazmac_yaz   = 1'b0;
                endcase
            end
            7'b0010011: begin
                yazmac_yaz = 1'b1;
                alu_sabit_sec   = 1'b1;
            end
            7'b0000011: begin
                yazmac_yaz  = 1'b1;
                alu_sabit_sec    = 1'b1;
                bellek_oku   = 1'b1;
                sonuc_sec = 1'b1;
            end
            7'b0100011: begin
                alu_sabit_sec   = 1'b1;
                bellek_yaz = 1'b1;
            end
            7'b1100011: begin
                dallanma      = 1'b1;
                alu_islemi = 3'b001;
            end
            default: ;
        endcase
    end
endmodule

module alu_32bit (
    input  logic [31:0] a, b,
    input  logic [2:0]  alu_islemi,
    output logic [31:0] sonuc,
    output logic        sifir
);
    logic [31:0] ve_sonucu, veya_sonucu;

    genvar i;
    generate
        for (i = 0; i < 32; i++) begin : bit_kapilari
            and ve_kapisi   (ve_sonucu[i],   a[i], b[i]);
            or  veya_kapisi (veya_sonucu[i], a[i], b[i]);
        end
    endgenerate

    always_comb begin
        case (alu_islemi)
            3'b000:  sonuc = a + b;
            3'b001:  sonuc = a - b;
            3'b010:  sonuc = ve_sonucu;
            3'b011:  sonuc = veya_sonucu;
            default: sonuc = 32'd0;
        endcase
    end

    assign sifir = (sonuc == 32'd0);
endmodule

module veri_bellegi (
    input  logic        clk, bellek_oku, bellek_yaz,
    input  logic [31:0] adres, yazma_verisi,
    output logic [31:0] okunan_veri
);
    logic [31:0] ram [0:255];

    always_ff @(posedge clk) begin
        if (bellek_yaz) ram[adres[9:2]] <= yazma_verisi;
    end

    assign okunan_veri = bellek_oku ? ram[adres[9:2]] : 32'd0;
endmodule

module riscv_single_cycle (
    input logic clk, rst
);
    logic [31:0] pc, komut, anlik_deger;
    logic [31:0] okunan_veri1, okunan_veri2, alu_b, alu_sonucu;
    logic [31:0] bellek_verisi, yazma_verisi;
    logic        yazmac_yaz, alu_sabit_sec, bellek_oku, bellek_yaz, sonuc_sec, dallanma;
    logic        sifir, pc_src;
    logic [2:0]  alu_islemi;

    assign pc_src           = dallanma & sifir;
    assign alu_b = alu_sabit_sec ? anlik_deger : okunan_veri2;
    assign yazma_verisi   = sonuc_sec ? bellek_verisi : alu_sonucu;

    program_counter pc_birimi (
        .clk(clk), .rst(rst), .pc_src(pc_src),
        .anlik_deger(anlik_deger), .pc(pc)
    );

    komut_bellegi komut_birimi (
        .adres(pc), .komut(komut)
    );

    yazmac_obegi yazmac_birimi (
        .clk(clk), .rst(rst), .yazmac_yaz(yazmac_yaz),
        .okuma_adresi1(komut[19:15]), .okuma_adresi2(komut[24:20]), .yazma_adresi(komut[11:7]),
        .yazma_verisi(yazma_verisi), .okunan_veri1(okunan_veri1), .okunan_veri2(okunan_veri2)
    );

    anlik_uretici anlik_birimi (
        .komut(komut), .anlik_deger(anlik_deger)
    );

    kontrol_birimi kontrol (
        .opcode(komut[6:0]), .funct3(komut[14:12]), .funct7_5(komut[30]),
        .yazmac_yaz(yazmac_yaz), .alu_sabit_sec(alu_sabit_sec), .bellek_oku(bellek_oku),
        .bellek_yaz(bellek_yaz), .sonuc_sec(sonuc_sec), .dallanma(dallanma),
        .alu_islemi(alu_islemi)
    );

    alu_32bit alu (
        .a(okunan_veri1), .b(alu_b), .alu_islemi(alu_islemi),
        .sonuc(alu_sonucu), .sifir(sifir)
    );

    veri_bellegi veri_birimi (
        .clk(clk), .bellek_oku(bellek_oku), .bellek_yaz(bellek_yaz),
        .adres(alu_sonucu), .yazma_verisi(okunan_veri2), .okunan_veri(bellek_verisi)
    );
endmodule
